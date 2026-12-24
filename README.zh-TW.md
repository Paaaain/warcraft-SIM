# jass-vm — Rust 原始碼級 JASS 虛擬機器

[简体中文](README.md) | [English](README.en.md) | **繁體中文**

本分支（`feat/jass-vm-rust`）只保留 **Rust** 相關的 JASS／Lua 工具原始碼與資料：原始碼級 JASS
虛擬機器、內建宿主、命令列、最小 prelude、上游規範／授權、範例與測試。原 Lua SIM 執行期
原始碼不在此分支。Rust VM 也可建置成主分支 Lua SIM 直接載入的 `jass_vm.dll`；SIM 端接入
改動位於配套分支 `feat/jass-vm-dll`。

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
- **Lua 5.3 C 模組 DLL**：`jass-vm-lua` crate 匯出 `luaopen_jass_vm`，可從 32 位元
  Windows Lua 5.3 載入並執行 JASS，提供 native hook、全域／陣列存取與統計。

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

# 建置供主分支 Lua SIM 載入的 32 位元 DLL
rustup target add i686-pc-windows-msvc
cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc
# -> target/i686-pc-windows-msvc/release/jass_vm_lua.dll
# 部署到主分支 SIM 時複製並重新命名為 bin/jass_vm.dll
```

完整 API、CLI、Lua 檢查範圍與測試說明見 [jass-vm/README.md](jass-vm/README.md)。

## 與 Lua SIM 整合

分支 `feat/jass-vm-dll` 基於 `main`，重用本分支的 Rust `jass-vm`，並加入：

- `bin/jass_vm.dll`：`jass-vm-lua` 的 32 位元 Windows 建置產物；
- `src/sim/jass_prelude.lua`：由 `data/api_db.lua` 產生 JASS 型別／native／常數宣告；
- 重寫的 `src/sim/modules/globals.lua`：不再有 Lua 版 JASS 解譯器，改由 DLL 解析、檢查、
  執行 `war3map.j`；native 呼叫透過 hook 轉回 SIM 的 `jass.common/code/japi/ai`，JASS
  code 值轉成可交給 SIM 觸發器排程呼叫的 Lua 回呼。

本地 292 項 main SIM 檢查全部通過，包含 8 項 `jass.globals` 與 `jass.debug.globaldef`。
整合分支也含完整 Rust VM 原始碼，可單獨檢出驗證。

## 邊界

這是 **JASS 語言虛擬機器**，不是 vJASS 編譯器或完整魔獸引擎：不包含單位／技能／地形／尋路等
遊戲邏輯，遊戲 native 預設為 stub；計時器是簡化 `f64` 秒排程，隨機數與 `StringHash`
為宿主近似實作；Lua 透過現成 5.3 執行環境只做語法檢查，不執行。DLL 僅支援 32 位元
Windows Lua 5.3；在 SIM 回呼中的 JASS `TriggerSleepAction` 尚不與 SIM 排程器合併。詳見
[jass-vm/README.md](jass-vm/README.md)。

核心 JASS 解析／型別檢查／位元組碼／VM 與數學運算基於 MIT/Apache-2.0 的
[openwar3](https://github.com/NCrashed/openwar3)，來源與修改紀錄見
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 與 `jass-vm/licenses/`。
