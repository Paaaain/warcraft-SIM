# 魔獸虛擬 SIM · Warcraft III Lua 離線模擬器

[简体中文](README.md) | [English](README.en.md) | **繁體中文**

在 Windows 上不啟動 Warcraft III，直接載入地圖／框架的 Lua 原始碼、推進虛擬時間、定位錯誤與
句柄洩漏，並驗證物編、JASS 初始化與地圖邏輯。本專案同時是一套通用 **AI Skill**：放到任意
魔獸地圖倉庫的 `.github\skills\warcraft-sim\`，即可讓 AI 以一致方式使用 SIM。

## 核心能力

- **語法與執行錯誤**：真實執行 Lua 5.3.5，捕捉語法／載入／回呼錯誤、nil 存取、參數型別錯誤與無窮迴圈。
- **虛擬時間**：計時器、觸發器、事件與排程回呼依虛擬時鐘推進，支援 `--warmup`、`--sample`。
- **句柄與洩漏**：追蹤 location、group、timer、trigger、frame 等句柄的建立／銷毀／引用，
  回報洩漏位置與銷毀後使用。
- **JASS 虛擬機器**：Rust VM（`bin/jass_vm.dll`）執行 `war3map.j` 的 `globals`／`config`→`main`；
  `common.j` 宣告、常數、75 個純函式、475 個狀態型 native 與 44 個樁在 VM 內執行或遷移。
- **JASS native**：`jass.common`／`code`／`japi`／`ai` 註解 native 3490/3490 有本地實作；
  多數是狀態建模或簡化公式，不等同真實引擎。
- **物編資料**：`jass.slk` 讀取 `data/lni/Custom/*.ini`；`--map` 疊加地圖 `table/*.ini`。
- **宿主程式庫**：`jass.log/console/runtime/debug/hook/bignum/message/selector/storm` 等；
  `jass.japi` 兼容常見平台擴充。
- **戰鬥輔助**：以物編驅動的簡化傷害／護甲／攻防／攻速／射程模型與 `sim.combat`。
- **AI Skill**：一次性 `sim` 斷言腳本、報告輸出、明確邊界與安裝器。

## JASS 虛擬機器

- Rust 原始碼位於 [jass-vm/](jass-vm/)；`bin/jass_vm.dll` 是 32 位元 Windows Lua 5.3 C 模組
  （入口 `luaopen_jass_vm`），負責 JASS 詞法、語法、型別檢查、位元碼執行與全域變數。
- `common.j` 的型別、1162 個 native 宣告與 426 個常數內建於 VM。75 個純函式（`Convert*`、
  字串／數值／數學轉換等）由 `jass-vm/src/common.rs` 執行；SIM Lua 側不再複製實作，而是透過
  `vm:pure_natives()` 取得名單，再用 `vm:call_name` 轉發到同一個 VM native。
- 475 個狀態型 common native 已遷入 VM bridge；SIM 保留世界狀態、事件與排程，Lua 包裝透過
  透明代理共享 VM 狀態。其餘狀態型 native 仍由 Lua SIM 實作，再經 VM native hook 呼叫；
  `jass.code`／`jass.japi`／`jass.ai` 的函式也透過同一 hook 綁定。
- `jass.globals` 透過 VM 載入並執行 `war3map.j`；JASS 條件／動作轉為 Lua 回呼後，由 SIM
  排程器依虛擬時間驅動。
- 重新建置 DLL：在 `jass-vm` 目錄執行
  `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc`，將
  `target/i686-pc-windows-msvc/release/jass_vm_lua.dll` 複製為 `bin/jass_vm.dll`。
  詳細 API、測試與設計見 [jass-vm/README.md](jass-vm/README.md)。

## 快速開始

需要 Windows 與 PowerShell／cmd；`bin\lua53.exe`、`bin\lua53.dll` 與 `bin\jass_vm.dll`
已隨倉庫提供。若 Lua 執行環境不完整，請執行 `setup.cmd` 修復或下載官方 Lua 5.3 執行環境。

```powershell
# 查看命令列說明
.\run.cmd --help

# 離線檢查：Lua 語法 + JASS 語法／型別／名稱（不執行）
.\run.cmd "D:\MyMap\scripts\main.lua" --check

# 載入冒煙測試（0 秒，列出未實作 native，暫不檢查初始化常駐句柄）
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --time 0 --stubs 20 --no-leak --verbose

# 推進 10 秒，讀取地圖物編與 LNI 工程
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --map "D:\MyMap\package" --time 10 --sample 1 --json "D:\MyMap\build\sim-tmp\run.json"
```

`run.cmd` 會依自身位置解析執行環境與資料目錄，可從任意目前目錄呼叫；地圖路徑建議使用絕對路徑。
結束碼：`0` 正常，`1` 有錯誤或 strict 洩漏，`2` 參數或環境錯誤。

### 常用選項

| 選項 | 作用 |
| --- | --- |
| `--check` | 不執行的離線檢查：Lua 遞迴語法 + 字面量 require 目標 + `war3map.j` 的 JASS 語法／型別／名稱 |
| `--time N` | 載入後推進 N 秒虛擬時間 |
| `--warmup N` | 先推進 N 秒再建立洩漏基準 |
| `--sample N` | 每 N 秒取樣一次句柄數量 |
| `--no-leak` / `--strict` / `--no-strict` | 控制洩漏檢查與結束碼 |
| `--stubs [N]` | 列出未實作的 native |
| `--verbose` | 顯示 print、日誌與遊戲訊息 |
| `--json FILE` / `--md FILE` | 匯出 JSON／Markdown 報告 |
| `--path DIR` | 追加 Lua 模組搜尋目錄，可重複 |
| `--map DIR` | 地圖工程／`table` 目錄：讀取 LNI 物編並自動尋找 `war3map.j` |
| `--data DIR` | `jass.storm`、產生檔案、`excel_data.lua` 的資料目錄 |
| `--war3map-j FILE` | 明確指定 JASS 初始化腳本 |
| `--compat [5.1]` | 兼容舊地圖的 Lua 5.1 介面 |

完整參數與執行模型見 [SKILL.md](SKILL.md) 與 `run.cmd --help`。

## 作為 AI Skill 使用

將**整個專案目錄**放到地圖倉庫的 `.github\skills\warcraft-sim\`，或使用內建安裝器：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\install_skill.ps1" -TargetProject "D:\MyMap" -Force
```

安裝後 AI 從該 skill 目錄的 [SKILL.md](SKILL.md) 取得觸發情境、最短流程、命令速查與安全邊界；
安裝器只複製執行器、原始碼、資料、Skill 資料與授權聲明，不修改地圖腳本，也不會自動提交或推送。

- [SKILL.md](SKILL.md)：Agent Skill 主入口
- [references/recipes.md](references/recipes.md)：常用命令與一次性檢查腳本範本
- [references/boundaries.md](references/boundaries.md)：能力／非能力對照表
- [references/jass-ydwe-compat.md](references/jass-ydwe-compat.md)：`jass.*` 與 YDWE master 的行為對照
- [ffi/README.md](ffi/README.md)：Lua 5.3/5.4 x86 的 XLSX／bignum／jass_check FFI DLL 分發包

## 目錄結構

```text
.
├─ SKILL.md                    # AI Skill 入口與使用規範
├─ references/                 # 邊界、配方、YDWE 行為對照
├─ tools/install_skill.ps1     # 安裝到地圖倉庫
├─ run.cmd / run.lua           # 執行器
├─ setup.cmd / setup.ps1       # Lua 執行環境修復／下載
├─ bin/                        # Lua 5.3.5、jass_vm.dll、xlsx_reader.dll、lni.dll
├─ src/                        # SIM Lua 原始碼與 VM/native 適配
├─ data/                       # api_db、meta 與 LNI 物編基礎資料
├─ jass-vm/                    # Rust JASS VM、FFI DLL 原始碼、測試與授權
├─ ffi/                        # Lua 5.3/5.4 x86 獨立 FFI 包（xlsx／bignum／jass_check）
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README*.md                  # 多語言說明
```

本地開發用的 `tests/`、`examples/`、`docs/`、`third_party/`、`logs/` 與 `test.cmd`
已加入 `.gitignore`，不隨倉庫發布。

## 物編與資料

- 基礎物編：`data/lni/Custom/*.ini`（預設）或 `data/lni/Melee/*.ini`（`--lni-data` 可切換）。
- 優先順序（低→高）：基礎 LNI → `--slk DIR` 額外 INI → `--map DIR` 的地圖 `table/*.ini`。
- `--map` 支援工程根、`table` 目錄本身或工程 `map/` 子目錄；新物件可依 `_parent` 繼承。
- `data/meta/` + `data/api_db.lua` 保存 native 簽名與平台註解。

## 明確邊界

**這是離線狀態模擬器，不是 Warcraft III 引擎。**

- 不做渲染、模型／貼圖、音訊、尋路、碰撞、真實 UI 佈局或完整輸入迴圈。
- 不讀取 MPQ/W3X/W3M 壓縮包，不產生／打包地圖，不注入遊戲程序。
- native 多為狀態建模或簡化公式；`ffi`、`lpeglabel` 是子集，`yasio` 無真實 socket。
- JASS 語法／型別／執行由 Rust VM 負責，但 JASS native 仍由 SIM 提供；不編譯 vJASS/Zinc，
  JASS 回呼內的 `TriggerSleepAction` 暫未與 SIM 排程器合併。
- `libxl.excel` 支援 `excel_data.lua` 快照，也可透過 Rust `bin/xlsx_reader.dll` 解析
  `.xlsx/.xlsm`（超級表／ListObject、樣式、公式快取、註解、圖表等；加密 xlsx 與舊 .xls/.xlsb 不支援）；
  `excel:read_bytes(data)`／`excel:read_json_bytes(data)` 可直接解析記憶體中的 xlsx 二進位資料，無需路徑。
- 報告只能作為**離線回歸證據**，不能替代真實遊戲驗證，也不能宣稱線上無問題。

詳細邊界見 [references/boundaries.md](references/boundaries.md)，更多資料見
[jass-vm/README.md](jass-vm/README.md) 與 [jass-vm/GAPS.md](jass-vm/GAPS.md)。

## 授權

本專案採用 MIT 授權；內建 Lua 5.3.5、LNI、openwar3 等第三方元件的授權與來源見
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 與 [jass-vm/licenses/](jass-vm/licenses/)。
