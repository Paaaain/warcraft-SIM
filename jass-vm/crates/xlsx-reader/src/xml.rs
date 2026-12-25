//! Small namespace-insensitive XML DOM parser. OOXML files are regular enough
//! that a compact parser is sufficient; it supports declarations, comments,
//! CDATA, numeric/named entities, self-closing tags and mixed text.

#[derive(Clone, Debug, Default)]
pub struct Node {
    pub name: String,
    pub attrs: Vec<(String, String)>,
    pub text: String,
    pub children: Vec<Node>,
}

impl Node {
    pub fn local_name(&self) -> &str {
        self.name.rsplit(':').next().unwrap_or(&self.name)
    }

    pub fn attr(&self, name: &str) -> Option<&str> {
        self.attrs
            .iter()
            .find(|(k, _)| k == name)
            .or_else(|| {
                self.attrs
                    .iter()
                    .find(|(k, _)| k.rsplit(':').next() == Some(name))
            })
            .map(|(_, v)| v.as_str())
    }

    pub fn attr_i64(&self, name: &str) -> Option<i64> {
        self.attr(name)
            .and_then(|v| v.trim().parse::<f64>().ok())
            .map(|v| v as i64)
    }

    pub fn attr_u32(&self, name: &str) -> Option<u32> {
        self.attr_i64(name).and_then(|v| u32::try_from(v).ok())
    }

    pub fn attr_f64(&self, name: &str) -> Option<f64> {
        self.attr(name).and_then(|v| v.trim().parse::<f64>().ok())
    }

    pub fn attr_bool(&self, name: &str, default: bool) -> bool {
        match self.attr(name) {
            Some("1") | Some("true") | Some("TRUE") => true,
            Some("0") | Some("false") | Some("FALSE") => false,
            _ => default,
        }
    }

    pub fn child(&self, local: &str) -> Option<&Node> {
        self.children.iter().find(|c| c.local_name() == local)
    }

    pub fn child_children(&self, local: &str) -> impl Iterator<Item = &Node> {
        self.children
            .iter()
            .filter(move |c| c.local_name() == local)
    }

    pub fn descendants(&self, local: &str) -> Vec<&Node> {
        let mut out = Vec::new();
        fn walk<'a>(node: &'a Node, local: &str, out: &mut Vec<&'a Node>) {
            if node.local_name() == local {
                out.push(node);
            }
            for child in &node.children {
                walk(child, local, out);
            }
        }
        walk(self, local, &mut out);
        out
    }

    pub fn text_content(&self) -> String {
        let mut out = String::new();
        fn walk(node: &Node, out: &mut String) {
            out.push_str(&node.text);
            for child in &node.children {
                walk(child, out);
            }
        }
        walk(self, &mut out);
        out
    }

    pub fn child_text(&self, local: &str) -> Option<String> {
        self.child(local).map(|n| n.text_content())
    }
}

pub fn parse(input: &str) -> Result<Node, String> {
    let bytes = input.as_bytes();
    let mut i = 0usize;
    let mut stack: Vec<Node> = Vec::new();
    let mut root: Option<Node> = None;
    while i < bytes.len() {
        let b = bytes[i];
        if b != b'<' {
            let start = i;
            while i < bytes.len() && bytes[i] != b'<' {
                i += 1;
            }
            let text = decode_entities(&input[start..i]);
            if let Some(node) = stack.last_mut() {
                node.text.push_str(&text);
            }
            continue;
        }
        if input[i..].starts_with("<!--") {
            if let Some(end) = input[i + 4..].find("-->") {
                i = i + 4 + end + 3;
                continue;
            }
            return Err("xml 注释未闭合".into());
        }
        if input[i..].starts_with("<![CDATA[") {
            if let Some(end) = input[i + 9..].find("]]>") {
                let text = &input[i + 9..i + 9 + end];
                if let Some(node) = stack.last_mut() {
                    node.text.push_str(text);
                }
                i = i + 9 + end + 3;
                continue;
            }
            return Err("xml CDATA 未闭合".into());
        }
        if input[i..].starts_with("<?") {
            if let Some(end) = input[i + 2..].find("?>") {
                i = i + 2 + end + 2;
                continue;
            }
            return Err("xml 处理指令未闭合".into());
        }
        if input[i..].starts_with("<!") {
            // DOCTYPE (possibly with an internal subset in brackets).
            let mut j = i + 2;
            let mut bracket_depth = 0i32;
            while j < bytes.len() {
                match bytes[j] {
                    b'[' => bracket_depth += 1,
                    b']' => bracket_depth -= 1,
                    b'>' if bracket_depth <= 0 => break,
                    _ => {}
                }
                j += 1;
            }
            i = j + 1;
            continue;
        }
        if input[i..].starts_with("</") {
            let mut j = i + 2;
            while j < bytes.len() && bytes[j] != b'>' {
                j += 1;
            }
            let name = input[i + 2..j].trim().to_string();
            if let Some(node) = stack.pop() {
                if node.local_name() != name.rsplit(':').next().unwrap_or(&name)
                    && node.name != name
                {
                    // Tolerate slightly mismatched closing tags, as XML produced by scripts can be messy.
                }
                if let Some(parent) = stack.last_mut() {
                    parent.children.push(node);
                } else {
                    root = Some(node);
                }
            }
            i = (j + 1).min(bytes.len());
            continue;
        }
        // Start tag.
        let mut j = i + 1;
        while j < bytes.len()
            && !bytes[j].is_ascii_whitespace()
            && bytes[j] != b'>'
            && bytes[j] != b'/'
        {
            j += 1;
        }
        let name = input[i + 1..j].to_string();
        let mut attrs = Vec::new();
        let mut self_closing = false;
        while j < bytes.len() {
            while j < bytes.len() && bytes[j].is_ascii_whitespace() {
                j += 1;
            }
            if j >= bytes.len() {
                break;
            }
            if bytes[j] == b'>' {
                j += 1;
                break;
            }
            if bytes[j] == b'/' {
                self_closing = true;
                j += 1;
                if j < bytes.len() && bytes[j] == b'>' {
                    j += 1;
                }
                break;
            }
            let a_start = j;
            while j < bytes.len()
                && !bytes[j].is_ascii_whitespace()
                && bytes[j] != b'='
                && bytes[j] != b'>'
                && bytes[j] != b'/'
            {
                j += 1;
            }
            let a_name = input[a_start..j].to_string();
            while j < bytes.len() && bytes[j].is_ascii_whitespace() {
                j += 1;
            }
            if j < bytes.len() && bytes[j] == b'=' {
                j += 1;
                while j < bytes.len() && bytes[j].is_ascii_whitespace() {
                    j += 1;
                }
                if j < bytes.len() && (bytes[j] == b'"' || bytes[j] == b'\'') {
                    let quote = bytes[j];
                    j += 1;
                    let v_start = j;
                    while j < bytes.len() && bytes[j] != quote {
                        j += 1;
                    }
                    let value = decode_entities(&input[v_start..j]);
                    j = (j + 1).min(bytes.len());
                    attrs.push((a_name, value));
                }
            }
        }
        let node = Node {
            name,
            attrs,
            text: String::new(),
            children: Vec::new(),
        };
        i = j;
        if self_closing {
            if let Some(parent) = stack.last_mut() {
                parent.children.push(node);
            } else {
                root = Some(node);
            }
        } else {
            stack.push(node);
        }
    }
    while let Some(node) = stack.pop() {
        if let Some(parent) = stack.last_mut() {
            parent.children.push(node);
        } else if root.is_none() {
            root = Some(node);
        }
    }
    root.ok_or_else(|| "xml 没有根元素".into())
}

fn decode_entities(input: &str) -> String {
    if !input.contains('&') {
        return input.to_string();
    }
    let mut out = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(pos) = rest.find('&') {
        out.push_str(&rest[..pos]);
        rest = &rest[pos + 1..];
        let Some(end) = rest.find(';') else {
            out.push('&');
            continue;
        };
        let entity = &rest[..end];
        let decoded = match entity {
            "amp" => Some('&'),
            "lt" => Some('<'),
            "gt" => Some('>'),
            "quot" => Some('"'),
            "apos" => Some('\''),
            _ if entity.starts_with("#x") || entity.starts_with("#X") => {
                u32::from_str_radix(&entity[2..], 16)
                    .ok()
                    .and_then(char::from_u32)
            }
            _ if entity.starts_with('#') => {
                entity[1..].parse::<u32>().ok().and_then(char::from_u32)
            }
            _ => None,
        };
        if let Some(ch) = decoded {
            out.push(ch);
            rest = &rest[end + 1..];
        } else {
            out.push('&');
        }
    }
    out.push_str(rest);
    out
}

pub fn decode_xml_bytes(bytes: &[u8]) -> Result<String, String> {
    if bytes.starts_with(&[0xFF, 0xFE]) {
        let mut units = Vec::with_capacity((bytes.len() - 2) / 2);
        for chunk in bytes[2..].chunks_exact(2) {
            units.push(u16::from_le_bytes([chunk[0], chunk[1]]));
        }
        return String::from_utf16(&units).map_err(|e| format!("xml UTF-16 解码失败: {e}"));
    }
    if bytes.starts_with(&[0xFE, 0xFF]) {
        let mut units = Vec::with_capacity((bytes.len() - 2) / 2);
        for chunk in bytes[2..].chunks_exact(2) {
            units.push(u16::from_be_bytes([chunk[0], chunk[1]]));
        }
        return String::from_utf16(&units).map_err(|e| format!("xml UTF-16 解码失败: {e}"));
    }
    let bytes = bytes.strip_prefix(&[0xEF, 0xBB, 0xBF]).unwrap_or(bytes);
    Ok(String::from_utf8_lossy(bytes).into_owned())
}
