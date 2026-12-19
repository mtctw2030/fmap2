# Youbike 查詢 (fmap2)

## 📱 專案簡介

**Youbike 查詢** 是一款使用 Flutter 開發的全台 YouBike 2.0 / 2.0E 即時站點查詢應用程式，整合 Google Maps 與交通部 TDX 公共自行車即時資料，支援 GPS 定位、移動地圖搜尋附近站點，以及詳細美觀的站點資訊卡片，可在 **iOS、Android 與 Web** 跨平台執行。

## ✨ 主要功能

### 全台 YouBike 即時查詢
- **支援全台主要 YouBike 縣市**：台北市、新北市、桃園市、新竹市、新竹縣、苗栗縣、台中市、嘉義市、嘉義縣、台南市、高雄市、屏東縣、台東縣。
- **跨縣市交界自動合併**：例如雙北或新竹縣市交界處會自動查詢鄰近縣市並合併結果。
- **無 YouBike 地區提示**：若定位或搜尋至未提供 YouBike 服務的地區（或附近無站點），畫面上方會顯示友善提示橫幅（如「目前該地區沒有 YouBike 服務」）。
- **資料快取與備援**：內建 30 秒城市快取以提升搜尋速度；台中市另保留本地 `assets/taichung.json` 備援資料。

### 站點標記與詳細資訊卡片
- **站點狀態顏色標記**：
  - 🟢 綠色：正常營運、車位充足
  - 🟠 橘色：車輛或車位偏少（≤ 2）
  - 🟡 黃色：目前無車可借
  - 🔴 紅色：暫停營運或車位已滿（無法還車）
- **美觀詳細資訊卡片**：點擊任一單車標記後，於畫面下方顯示完整卡片（不與原生小氣泡重疊），包含：
  - 營運狀態徽章與站點名稱（`🚲`）
  - 站點地址（`📍`）
  - 直線距離與預估步行時間（`🚶` / `⏱️`）
  - 大字體彩色數據方塊：**可借車輛**（`🚲`）、**電輔車**（`⚡`）、**可還空位**（`🅿️`）
  - 資料最後更新時間（`🕒`）
- **繁體中文字型優化**：採用 `GoogleFonts.notoSansTc`，確保 Web 與行動裝置繁體中文清晰顯示。

### 定位與搜尋
- **GPS 定位**：使用 `geolocator` 取得目前位置並自動移動地圖。
- **區域搜尋**：拖曳地圖後點擊「🔍 搜尋此區域站點」即可查詢畫面中心 1 公里內的站點。
- **快速回到定位**：右下角定位按鈕可一鍵重新定位。

## 🏗️ 技術架構與核心檔案

- **框架**：Flutter 3.50.0+（採用 `material_ui` 與 `cupertino_ui` 套件）
- **地圖**：`google_maps_flutter`（iOS / Android / Web）
- **定位**：`geolocator`
- **字型**：`google_fonts`（`Noto Sans TC`）

```text
lib/
  ├── main.dart                         # 應用程式入口（啟動前初始化原生 Maps API Key）
  ├── native_map_view.dart              # 主地圖畫面、定位、區域搜尋與無站點提示
  ├── ubike_service.dart                # 全台 TDX YouBike API 查詢、縣市判斷與快取
  ├── marker_helper.dart                # 自訂單車地圖標記繪製
  ├── config/
  │   └── maps_api_key.dart             # Google Maps API Key 管理（支援 dart-define 與混淆還原）
  ├── widgets/
  │   └── station_detail_card.dart      # 站點詳細資訊卡片元件
  └── l10n/                             # 多語系設定（繁體中文 / 英文）
assets/
  └── taichung.json                     # 台中市離線備援站點資料
android/                                # Android 平台設定（Gradle 9.3.1 / AGP 9.1.1）
ios/                                    # iOS 平台設定（AppDelegate 透過 MethodChannel 注入 Key）
web/                                    # Web 平台設定（動態載入 Google Maps JS API）
```

## 🔐 Google Maps API Key 安全管理

本專案原始碼中**不存放任何明文 API Key**，各平台注入方式如下：
- **Dart / iOS**：由 `lib/config/maps_api_key.dart` 優先讀取 `--dart-define=GOOGLE_MAPS_API_KEY=...`，未指定時還原 XOR + Base64 編碼金鑰，並於 `main()` 透過 `MethodChannel`（`com.mtc98.ubikemap/maps_config`）傳給 `ios/Runner/AppDelegate.swift` 呼叫 `GMSServices.provideAPIKey`。
- **Android**：`AndroidManifest.xml` 使用 `${MAPS_API_KEY}`，由 `android/app/build.gradle.kts` 依序讀取 `dart-defines`、`android/secrets.properties` 或還原混淆金鑰注入 `manifestPlaceholders`。
- **Web**：`web/index.html` 透過腳本動態組裝並載入 Google Maps JavaScript API。

如需於建置或執行時指定自訂金鑰，可加上參數：
```bash
flutter run --dart-define=GOOGLE_MAPS_API_KEY=你的金鑰
```

## 🚀 快速開始

### 環境需求
- Flutter SDK >= 3.50.0（Dart >= 3.9.2）
- Xcode（iOS 建置與實機測試）
- Android SDK / Gradle 9.3.1+（Android 建置）

### 安裝與執行
```bash
flutter pub get

# 執行 Web
flutter run -d chrome

# 執行 iOS 實機
flutter run -d <iOS裝置ID>

# 執行 Android 裝置
flutter run -d <Android裝置ID>
```

### 打包發佈
```bash
# 打包 Android Release APK
flutter build apk --release

# 打包 Web 靜態網站（部署 GitHub Pages 時可加上 --base-href）
flutter build web --release
```

## 📦 應用程式資訊

- **應用名稱**：`Youbike 查詢`
- **Android Package / iOS Bundle ID**：`com.mtc98.ubikemap`

## 📝 更新日誌

### v1.3.0 (2026-12-19)
- **⚡ 快速篩選膠囊列**：搜尋框下方新增「全部｜🚲 有車可借｜⚡ 電輔車｜🅿️ 有空位｜⭐ 收藏」一鍵即時過濾地圖站點。
- **⭐ 常用站點收藏（我的最愛）**：透過 `shared_preferences` 儲存收藏站點於本機，點擊卡片右上角星號即可加入／取消收藏，從上方收藏清單可一秒檢視常用站點即時車況並飛往該站。
- **ℹ️ 顏色圖例說明與 🔄 單站即時更新**：右下角新增 🟢🟠🟡🔴 四色圖例說明按鈕；站點資訊卡片新增「即時更新」按鈕，強制略過快取抓取最新剩餘車輛與空位。
- **🎨 3D 質感圖標與立體單車標記**：更新全平台 3D 質感 App 圖示、四角透明圓角啟動圖與立體單車地圖標記。
- **👆 強化站點視窗關閉體驗**：單車資訊視窗除了可按右上角 `✕` 關閉外，點擊視窗以外任意處也會自動關閉，避免誤觸其他站點。

### v1.2.0 (2026-12-18)
- **全台關鍵字搜尋**：上方新增站點／地址關鍵字搜尋框（支援「台／臺」自動正規化與防抖查詢），點選結果自動飛往該站並開啟資訊卡片。
- **單車圖示動態縮放（數量＋縮放混合策略）**：依站點密集度自動分 3 級（1～9 站原大小、10～25 站小 1/3、26 站以上小一半），雙指放大看街口時自動放大方便點擊。
- **動態漸層透明啟動畫面**：加入 3.5 秒暖金黃動態漸層啟動畫面（含 `Ubike 查詢 v1.2.0`、`made by 梅問題 ©`），並延後定位授權請求避免遮擋啟動畫面。
- **Web 與跨平台體驗優化**：加入 `pointer_interceptor` 解決 Web／LINE 內建瀏覽器點擊穿透問題；更換專屬 Ubike 網頁 Favicon 與 PWA 圖示；修正 Android 大字體下定位按鈕重疊問題與新版 Xcode iOS Pod 編譯問題。

### v1.1.0 (2026-12-15)
- **Flutter 3.50.0 相容與零警告**：遷移至 `material_ui` 與 `cupertino_ui` 套件，排除自動生成本地化檔案過時警告，`flutter analyze` 達成 0 errors / 0 warnings。
- **API Key 安全升級**：更新新版 Google Maps API Key，全面移除 Dart / iOS / Android / Web 原始碼中的明文金鑰，支援 `--dart-define=GOOGLE_MAPS_API_KEY` 注入。
- **站點資訊卡片大改版**：新增 `StationDetailCard`，放大字體並加入表情符號、營運狀態徽章、電輔車數量、地址、步行時間與更新時間；移除重複的原生小氣泡視窗，並改用 `Noto Sans TC` 解決 Web 中文字型缺失警告。
- **擴充支援全台 YouBike 城市**：支援台北、新北、桃園、新竹、苗栗、台中、嘉義、台南、高雄、屏東、台東等縣市查詢，無 YouBike 服務地區自動顯示提示訊息。
- **應用程式更名**：全平台（iOS、Android、Web、多語系）應用名稱統一更新為 **Youbike 查詢**。
- **Android 建置升級**：更新 Gradle 至 `9.3.1`、AGP 至 `9.1.1`，並修正 Kotlin `compilerOptions` 與無 `key.properties` 時的簽章備援。

### v1.0.0 (2025-01-21)
- 初始版本發布，支援台中市 YouBike 2.0 即時查詢與 GPS 定位。
