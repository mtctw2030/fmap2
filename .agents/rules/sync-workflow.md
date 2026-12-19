# fmap2 同步與備份工作流程規則

當使用者在 `fmap2` 專案完成程式碼修改並測試成功後，應主動協助執行（或詢問是否立即執行）同步與備份流程：

1. **Git 版本同步**：將已確認的修改 commit 並推送至 `origin/main`（`https://github.com/mtctw2030/fmap2.git`）。
2. **Tailscale 另一台裝置同步**：
   - 另一台裝置為 MacBook Air（SSH 別名 `macbook`，Tailscale IP `100.78.225.119`，專案路徑 `/Users/test/Desktop/01_專案開發/地圖專案/fmap2`）。
   - 當 Tailscale 有連線時，透過 `git pull --rebase --autostash` 同步另一台裝置，保留版本紀錄並避免環境自動產生檔（如 `GeneratedPluginRegistrant.swift`、`Podfile.lock`）造成拉取衝突。
3. **Google Drive 雙重備份（最新鏡像 + 歷史壓縮檔）**：
   - 使用專案內的 `./scripts/sync_and_backup.sh` 執行完整流程（會自動排除 `build/`、`.dart_tool/`、`Pods/` 等編譯快取）。
   - 若本機已安裝 Google Drive 桌面版，腳本會自動寫入 Google Drive 同步目錄；若未安裝桌面版，會先在 `~/Backups/fmap2` 產生鏡像與 `.tar.gz` 快照，若使用者已啟用 Google Drive 插件，則主動協助將最新 `.tar.gz` 上傳至 Google Drive。
