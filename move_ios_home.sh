#!/bin/bash

# --- 定向遷移腳本：只將 iOS 搬回硬碟，Android 留在 SSD ---

SSD_PATH="/Volumes/1T/2026"
SOURCE_IOS="$SSD_PATH/CoreSimulator/CoreSimulator"
TARGET_IOS="/Library/Developer/CoreSimulator"

echo "--- 🚀 開始定向遷移：iOS 搬家回家，Android 留在 SSD ---"

# 1. 安全檢查：確保 SSD 已連接
if [ ! -d "$SOURCE_IOS" ]; then
    echo "❌ 錯誤：在 SSD 上找不到 iOS 資料夾 ($SOURCE_IOS)"
    echo "請確認 SSD 已連接且名稱為 1T"
    exit 1
fi

# 2. 強制解除掛載：避免磁碟鏡像佔用導致搬移失敗
echo "📦 正在檢查並解除掛載中的 iOS 鏡像..."
sudo diskutil unmount force /Library/Developer/CoreSimulator/Volumes/iOS_23E254a 2>/dev/null

# 3. 移除舊的連結 (傳送門)
if [ -L "$TARGET_IOS" ]; then
    echo "🔗 發現 iOS 傳送門，正在移除..."
    sudo rm "$TARGET_IOS"
elif [ -d "$TARGET_IOS" ]; then
    echo "⚠️ 警告：$TARGET_IOS 已經是一個實體資料夾。"
    echo "正在嘗試清理並準備搬移..."
    sudo rm -rf "$TARGET_IOS"
fi

# 4. 正式搬移資料
echo "🚚 正在將 iOS 資料從 SSD 搬回 MacBook 硬碟 (這需要一點時間)..."
sudo mv "$SOURCE_IOS" "$TARGET_IOS"

# 5. 驗證結果
echo "--- ✅ 遷移完成！ ---"
echo "📍 iOS 狀態："
ls -ld /Library/Developer/CoreSimulator
echo ""
echo "📍 Android 狀態 (應保持在 SSD)："
ls -ld ~/Library/Android

echo ""
echo "💡 大哥哥，現在請重啟電腦，然後再嘗試編譯喔！"
