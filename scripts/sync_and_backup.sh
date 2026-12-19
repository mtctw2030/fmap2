#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# fmap2 一鍵同步與備份腳本
# 1. 推送 Git 到 GitHub (origin)
# 2. 若 Tailscale 連線正常，透過 SSH 讓 MacBook Air 自動 git pull --rebase --autostash
# 3. 產生乾淨鏡像資料夾 (latest/) + 帶時間戳記歷史壓縮檔 (archives/*.tar.gz)
#    自動優先存到本機 Google Drive；若尚未安裝桌面版則先存到 ~/Backups/fmap2
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_NAME="$(basename "$PROJECT_DIR")"

# 自動判斷目前所在機器，決定要同步的另一台裝置 (Tailscale SSH)
CURRENT_USER="$(whoami)"
if [[ "$CURRENT_USER" == "mtc98" ]]; then
  DEFAULT_REMOTE_HOST="macbook"
  DEFAULT_REMOTE_DIR="/Users/test/Desktop/01_專案開發/地圖專案/fmap2"
  LOCAL_PEER_NAME="mac-mini"
else
  DEFAULT_REMOTE_HOST="macmini"
  DEFAULT_REMOTE_DIR="/Users/mtc98/Desktop/01_專案開發/地圖專案/fmap2"
  LOCAL_PEER_NAME="macbook"
fi
REMOTE_HOST="${TAILSCALE_SSH_HOST:-$DEFAULT_REMOTE_HOST}"
REMOTE_PROJECT_DIR="${TAILSCALE_REMOTE_DIR:-$DEFAULT_REMOTE_DIR}"

# 備份設定
KEEP_ARCHIVES="${KEEP_ARCHIVES:-10}"
CUSTOM_BACKUP_DIR="${GDRIVE_BACKUP_DIR:-}"

DO_PUSH=true
DO_REMOTE=true
DO_BACKUP=true

usage() {
  cat <<EOF
用法: $(basename "$0") [選項]

選項:
  --no-push            不執行 git push
  --no-remote          略過 Tailscale 遠端同步 ($REMOTE_HOST)
  --no-backup          略過鏡像與壓縮檔備份
  --backup-dir <路徑>  指定備份目錄（覆蓋 Google Drive 自動偵測）
  --keep <數量>        保留最近幾份壓縮快照（預設: $KEEP_ARCHIVES）
  -h, --help           顯示說明
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-push)    DO_PUSH=false; shift ;;
    --no-remote)  DO_REMOTE=false; shift ;;
    --no-backup)  DO_BACKUP=false; shift ;;
    --backup-dir) CUSTOM_BACKUP_DIR="$2"; shift 2 ;;
    --keep)       KEEP_ARCHIVES="$2"; shift 2 ;;
    -h|--help)    usage; exit 0 ;;
    *)            echo "❌ 未知參數: $1"; usage; exit 1 ;;
  esac
done

cd "$PROJECT_DIR"
BRANCH="$(git rev-parse --abbrev-ref HEAD)"
TIMESTAMP="$(date +"%Y%m%d_%H%M%S")"

echo "=================================================="
echo "🚀 專案同步與備份：${PROJECT_NAME} (分支: ${BRANCH})"
echo "=================================================="

# ------------------------------------------------------------------------------
# 步驟 1：Git 檢查與推送
# ------------------------------------------------------------------------------
if [[ "$DO_PUSH" == true ]]; then
  echo ""
  echo "📦 [1/3] 檢查 Git 狀態並推送到 origin/$BRANCH ..."
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "⚠️  偵測到本機尚有未提交的變更："
    git status -s
    echo "ℹ️  將只推送已 commit 的進度（未 commit 的修改不會被推上 GitHub）。"
  fi

  AHEAD_COUNT="$(git rev-list --count "origin/$BRANCH..HEAD" 2>/dev/null || echo "0")"
  if [[ "$AHEAD_COUNT" -gt 0 ]]; then
    if GIT_TERMINAL_PROMPT=0 git push origin "$BRANCH" 2>/dev/null; then
      echo "✅ 已推送 $AHEAD_COUNT 筆 commit 到 origin/$BRANCH"
    else
      echo "⚠️  尚未設定 GitHub 推送憑證，已略過 GitHub 推送（將改由 Tailscale 直連同步至 ${REMOTE_HOST}）。"
    fi
  else
    echo "✅ origin/$BRANCH 已是最新，無需推送。"
  fi
else
  echo ""
  echo "⏭️  [1/3] 已略過 Git 推送 (--no-push)"
fi

# ------------------------------------------------------------------------------
# 步驟 2：Tailscale 遠端同步
# ------------------------------------------------------------------------------
if [[ "$DO_REMOTE" == true ]]; then
  echo ""
  echo "🌐 [2/3] 檢查 Tailscale 並同步至另一台裝置 ($REMOTE_HOST) ..."
  if ssh -o BatchMode=yes -o ConnectTimeout=5 "$REMOTE_HOST" "true" 2>/dev/null; then
    echo "🔗 已連上 ${REMOTE_HOST}，正在透過 Tailscale 直連同步 Git 分支 ${BRANCH} ..."
    git push --force "ssh://${REMOTE_HOST}${REMOTE_PROJECT_DIR}" "HEAD:refs/remotes/${LOCAL_PEER_NAME}/${BRANCH}"
    ssh -o BatchMode=yes -o ConnectTimeout=10 "$REMOTE_HOST" \
      "cd \"$REMOTE_PROJECT_DIR\" && git rebase --autostash \"refs/remotes/${LOCAL_PEER_NAME}/${BRANCH}\" && git log -n 1 --oneline"
    echo "✅ ${REMOTE_HOST} 同步完成！"
  else
    echo "⚠️  目前無法連上 ${REMOTE_HOST}（可能未開機或未連 Tailscale），已略過遠端同步。"
  fi
else
  echo ""
  echo "⏭️  [2/3] 已略過 Tailscale 遠端同步 (--no-remote)"
fi

# ------------------------------------------------------------------------------
# 步驟 3：備份（最新鏡像資料夾 + 歷史壓縮檔）
# ------------------------------------------------------------------------------
detect_backup_root() {
  if [[ -n "$CUSTOM_BACKUP_DIR" ]]; then
    echo "$CUSTOM_BACKUP_DIR"
    return
  fi

  # 自動偵測 macOS Google Drive for Desktop 掛載點
  local gd_root=""
  for candidate in \
    "$HOME"/Library/CloudStorage/GoogleDrive-*/"My Drive" \
    "$HOME"/Library/CloudStorage/GoogleDrive-*/"我的雲端硬碟"; do
    if [[ -d "$candidate" ]]; then
      gd_root="$candidate/Backups/$PROJECT_NAME"
      break
    fi
  done

  if [[ -n "$gd_root" ]]; then
    echo "$gd_root"
  else
    echo "$HOME/Backups/$PROJECT_NAME"
  fi
}

if [[ "$DO_BACKUP" == true ]]; then
  echo ""
  echo "☁️  [3/3] 建立乾淨鏡像與歷史壓縮檔備份 ..."

  BACKUP_ROOT="$(detect_backup_root)"
  MIRROR_DIR="$BACKUP_ROOT/latest"
  ARCHIVE_DIR="$BACKUP_ROOT/archives"
  ARCHIVE_FILE="$ARCHIVE_DIR/${PROJECT_NAME}_${TIMESTAMP}.tar.gz"

  IS_GDRIVE=false
  if [[ "$BACKUP_ROOT" == *"CloudStorage/GoogleDrive"* ]]; then
    IS_GDRIVE=true
  fi

  mkdir -p "$MIRROR_DIR" "$ARCHIVE_DIR"

  EXCLUDES=(
    "--exclude=build/"
    "--exclude=.dart_tool/"
    "--exclude=.gradle/"
    "--exclude=android/.gradle/"
    "--exclude=android/app/build/"
    "--exclude=ios/Pods/"
    "--exclude=ios/.symlinks/"
    "--exclude=macos/Pods/"
    "--exclude=macos/Flutter/ephemeral/"
    "--exclude=linux/flutter/ephemeral/"
    "--exclude=windows/flutter/ephemeral/"
    "--exclude=coverage/"
    "--exclude=.DS_Store"
    "--exclude=*.log"
  )

  # 3a. 更新最新乾淨鏡像資料夾
  rsync -a --delete "${EXCLUDES[@]}" "$PROJECT_DIR/" "$MIRROR_DIR/"
  echo "✅ 最新鏡像已更新：$MIRROR_DIR"

  # 3b. 建立帶時間戳記的歷史壓縮檔
  tar -czf "$ARCHIVE_FILE" "${EXCLUDES[@]}" -C "$(dirname "$PROJECT_DIR")" "$PROJECT_NAME"
  ARCHIVE_SIZE="$(du -h "$ARCHIVE_FILE" | awk '{print $1}')"
  echo "✅ 歷史壓縮檔已建立：$ARCHIVE_FILE ($ARCHIVE_SIZE)"

  # 3c. 清理舊的壓縮快照，只保留最近 KEEP_ARCHIVES 份
  if [[ "$KEEP_ARCHIVES" -gt 0 ]]; then
    OLD_ARCHIVES="$(ls -1t "$ARCHIVE_DIR/${PROJECT_NAME}_"*.tar.gz 2>/dev/null | tail -n +$((KEEP_ARCHIVES + 1)) || true)"
    if [[ -n "$OLD_ARCHIVES" ]]; then
      echo "$OLD_ARCHIVES" | while IFS= read -r old_file; do
        rm -f "$old_file"
      done
      echo "🧹 已清理舊快照，保留最近 $KEEP_ARCHIVES 份。"
    fi
  fi

  if [[ "$IS_GDRIVE" == true ]]; then
    echo "🎉 已直接寫入本機 Google Drive 同步資料夾！"
  else
    echo "ℹ️  目前本機未偵測到 Google Drive 桌面版，備份已暫存於：$BACKUP_ROOT"
    echo "   （安裝 Google Drive for Desktop 後會自動偵測並直接備份到 Google Drive，或可請 Antigravity 透過 Google Drive 插件上傳壓縮檔）"
  fi
else
  echo ""
  echo "⏭️  [3/3] 已略過備份 (--no-backup)"
fi

echo ""
echo "=================================================="
echo "✨ 全部流程完成！"
echo "=================================================="
