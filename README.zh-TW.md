# jass-vm — Rust 原始碼級 JASS 虛擬機器

[简体中文](README.md) | [English](README.en.md) | **繁體中文**

本分支（`feat/jass-vm-rust`）只保留 **Rust** 相關的 JASS／Lua 工具原始碼與資料：原始碼級 JASS
虛擬機器、內建宿主、命令列、最小 prelude、上游規範／授權、範例與測試。原 Lua SIM 執行期
原始碼不在此分支。

## 功能

- **完整 JASS 語言**（Warcraft III 1.27b 語意）：詞法／語法、型別檢查、位元組碼編譯與執行；
  另支援 1.29 整數 `%` 擴充。
- 變數／常數／陣列／遞迴／程式碼值／全部表達式／短路求值／`if`／`loop`／`return`／`debug`。
- 32 位整數回繞、確定性軟浮點實數、每執行緒 300,000 操作上限、休眠／恢復與錯誤隔離。
- 內建宿主：轉換、字串、數學、隨機、輸出、計時器、觸發器／條件／動作、
  `TriggerSleepAction`、`ExecuteFunc`、玩家／句柄與 `GetHandleId`。
- 未實作的遊戲 native 可傳回型別預設 stub（`--strict-natives` 可要求全部實作）。
- **Lua 語法檢查**：Rust 呼叫隨附的現成 Lua 5.3 執行環境編譯檢查，不執行 Lua；可遞迴檢查地圖 `.lua` 檔案。
- **自訂 native 註冊**：`Engine::load_with_natives` 在載入前註冊；可新增或覆蓋內建實作。

## 快速開始

需要 Rust 1.85+（本機以 Rust 1.100 驗證）；零第三方 crates，可離線建置。

```powershell
cd jass-vm
cargo test --offline --workspace
cargo run --release -- examples/hello.j --time 1
cargo run --release -- examples/triggers.j --time 1

# JASS 型別檢查／Lua 語法檢查
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>
cargo run --release -- lua-check <地圖腳本目錄>
cargo run --release -- --check <單一檔案.lua>
```

完整 API、CLI、Lua 檢查範圍與測試說明見 [jass-vm/README.md](jass-vm/README.md)。

## 邊界

這是 **JASS 語言虛擬機器**，不是 vJASS 編譯器或完整魔獸引擎：不包含單位／技能／地形／尋路等
遊戲邏輯，遊戲 native 預設為 stub；計時器是簡化 `f64` 秒排程，隨機數與 `StringHash`
為宿主近似實作；Lua 透過現成 5.3 執行環境只做語法檢查，不執行。詳見 [jass-vm/README.md](jass-vm/README.md)。

核心 JASS 解析／型別檢查／位元組碼／VM 與數學運算基於 MIT/Apache-2.0 的
[openwar3](https://github.com/NCrashed/openwar3)，來源與修改紀錄見
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 與 `jass-vm/licenses/`。
