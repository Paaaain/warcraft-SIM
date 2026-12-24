# 第三方組件與來源說明

本分支只包含 Rust `jass-vm` 及相關資料；原 Lua SIM 的 Lua 執行環境、LNI 解析器、物編資料
等不在此分支。

## JASS 解析器、類型檢查、位元組碼、VM 與實數運算

- 來源：[NCrashed/openwar3](https://github.com/NCrashed/openwar3) 的 `ow3-jass` 與 `ow3-math`。
- 上游提交：`95a6f26cb8ba56a80d85fbfd4ab0f96e0c8fd140`（2026-12-08）。
- 上游授權：MIT OR Apache-2.0；完整副本位於
  `jass-vm/licenses/openwar3-LICENSE-MIT` 與 `jass-vm/licenses/openwar3-LICENSE-APACHE`。
- 目錄：`jass-vm/crates/ow3-jass/`、`jass-vm/crates/ow3-math/`；上游語言/數學規範參考副本位於
  `jass-vm/specs/`。
- 本專案修改：
  - 在 `ow3-jass` 增加 1.29 風格整數 `%` 運算子（`BinaryOperator::Modulo`，與 `*`/`/` 同級，
    僅整數，截斷餘數，除零報錯）；
  - 新增 `jass-vm/crates/jass-vm/`：CLI、可嵌入 `Engine`、native host、計時器/觸發器排程、
    Lua 語法檢查器、prelude、範例與測試；
  - 格式化與整合期間必要的少量調整。

## 規範/參考資料

`jass-vm/specs/` 中的 SPEC 文件與 `.tsv` 資料表來自上述 openwar3 倉庫，隨其專案授權提供，
僅供語言與算術實現參考。沒有包含任何 Warcraft III 模型、貼圖、音訊或地圖資源。

## Lua 5.3.5 運行時（jass-vm/vendor/lua/bin/）

- 檔案：`lua53.exe`、`lua53.dll`（Windows 32 位），沿用本倉庫主分支既有的 LuaBinaries
  Lua 5.3.5 運行時。`lua53.exe` 用於 `jass-vm lua-check` 的 Lua 語法編譯檢查；
  `jass_vm.dll`（`crates/jass-vm-lua`）也動態鏈接這份 `lua53.dll`，作為主分支 Lua SIM
  載入的 Lua 5.3 C 模組。
- 來源：https://www.lua.org/ 、https://luabinaries.sourceforge.net/ 。
- 授權：MIT License（見 `jass-vm/vendor/lua/LICENSE`）。
- 只以子進程方式啟動 `lua53.exe` 執行 `loadfile`；Rust VM 不鏈接此 DLL，也不包含原 Lua SIM
  的宿主模組/物編資料/入口。`jass-vm-lua` 透過 Lua 5.3 C API 與 `lua53.dll` 交互，不包含
  Lua 源碼或原 Lua SIM 的 JASS 解釋器。

## 本專案程式碼

`jass-vm` 新增的宿主、CLI、Lua 語法檢查器、Lua C 模組橋接與測試採用本倉庫的 MIT 授權（見 `LICENSE`）；
vendored `ow3-jass`/`ow3-math` 仍依其原授權 MIT OR Apache-2.0 提供。
