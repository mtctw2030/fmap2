# YouBike 台中 API 修正 Patch 摘要

## 問題診斷
- **原始錯誤**: `ClientException: Failed to fetch` 從 ybjson02.youbike.com.tw:60008
- **根本原因**: TLS/SSL 證書驗證失敗（自簽或無效證書）或網路防火牆阻擋埠 60008
- **平台**: Flutter Mobile (Android)
- **AGP 問題**: AGP 版本不一致（8.2.2 vs 8.7.3），未相容 AGP 9+ 新 DSL

## 修正清單

### 1️⃣ lib/ubike_service.dart - TLS 容錯支援
**新增特性**:
- 添加 `dart:io.HttpClient` 和 `package:http.io_client.IOClient` 以支援自簽證書驗證
- 新建 `_createHttpClient()` 函數：
  - Web 平台：使用標準 http.Client()
  - 非 Web 平台（Mobile/Desktop）：使用 IOClient + badCertificateCallback
  - 開發模式（kDebugMode）：自動允許自簽/無效證書
  - 生產模式：嚴格驗證（返回 false）

**修改方法**:
- `_ensureToken()`: 使用新的 `_createHttpClient()` 取代直接 `http.post()`
- `fetchStations()`: 
  - 初始化 `final client = _createHttpClient();`
  - 使用 `client.get()` 代替 `http.get()`
  - 方法結束呼叫 `client.close()` 以釋放資源
- 增加詳細日誌：Token 取得成功、API 成功次數等

**代碼範例**:
```dart
// 非 Web 平台自簽證書容錯
httpClient.badCertificateCallback = (cert, host, port) {
  debugPrint('⚠️ TLS 警告：$host:$port，開發模式已略過驗證');
  return kDebugMode;  // 開發時允許，生產時拒絕
};
```

### 2️⃣ android/build.gradle.kts - AGP 版本升級
- AGP: `8.2.2` → `9.0.0`
- 原因: 與 Flutter Gradle plugin 相容，支援新的 DSL

### 3️⃣ android/settings.gradle.kts - AGP 版本統一
- AGP: `8.7.3` → `9.0.0`
- 與 build.gradle.kts 版本一致

### 4️⃣ android/gradle.properties - 新 DSL 設定
- `android.newDsl=false` → `android.newDsl=true`
- AGP 9.0+ 強制使用新 DSL，舊設定被忽略

## 驗證方法

### 編譯驗證
```bash
flutter analyze lib/ubike_service.dart
# 預期: ✅ No issues found!

flutter build apk  # 或 iOS
# 預期: 無編譯錯誤
```

### 執行驗證
1. 執行應用，觀察日誌：
   ```
   ✅ 已取得 TDX 訪問令牌
   ✅ TDX API 抓取成功: NNN 站
   ```
2. 若 TDX API 仍失敗（證書問題），會自動載入本地備援：
   ```
   ❌ TDX API 抓取失敗: ...
   📦 嘗試載入本地備援資料...
   ✅ 本地備援載入成功: NNN 站
   ```

## 生產環境建議

⚠️ **重要**: 開發用的 TLS 容錯（badCertificateCallback = kDebugMode）僅適合開發/除錯。
生產環境應：
1. 確保服務器使用有效的 SSL 證書
2. 改為 `badCertificateCallback = false` 或刪除此回調以強制驗證
3. 若無法升級證書，考慮使用 Proxy/API Gateway（帶有有效證書）

## 文件變更
- ✅ lib/ubike_service.dart (7 行改增，+導入)
- ✅ android/build.gradle.kts (AGP 版本)
- ✅ android/settings.gradle.kts (AGP 版本)
- ✅ android/gradle.properties (newDsl 設定)

## 後續測試建議
1. 在 Android 設備上運行並檢查日誌
2. 測試網路斷線時的本地備援載入
3. 確認地圖正確顯示台中市站點
4. 檢查 TLS 警告日誌（開發模式下）
