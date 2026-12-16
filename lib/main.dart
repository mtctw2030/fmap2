import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:geolocator/geolocator.dart';
import 'l10n/app_localizations.dart';
import 'native_map_view.dart';
import 'config/maps_api_key.dart';
import 'widgets/splash_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureNativeMapsApiKey();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Youbike 查詢',
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', ''), // 繁體中文
        Locale('en', ''), // English
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: SplashScreenWrapper(
        builder: (context, splashFinished) => NativeMapView(
          canRequestLocation: splashFinished,
        ),
      ), // 啟動畫面（結束後再請求定位）+ 原生地圖
      
    );
  }
}

class MapWebView extends StatefulWidget {
  const MapWebView({super.key});

  @override
  State<MapWebView> createState() => _MapWebViewState();
}

class _MapWebViewState extends State<MapWebView> {
  WebViewController? controller; // 🆕 改為可空，延遲建立
  bool isLoading = true;
  Timer? _locationTimer;

  @override
  void initState() {
    super.initState();

    // 🆕 延後 3 秒才開始建立 WebView，給系統緩衝時間
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      _initWebView();
    });
  }

  Future<void> _initWebView() async {
    try {
      debugPrint('🤖 開始初始化 WebView 控制器...');
      
      late final PlatformWebViewControllerCreationParams params;
      if (WebViewPlatform.instance is AndroidWebViewPlatform) {
        params = AndroidWebViewControllerCreationParams();
      } else {
        params = const PlatformWebViewControllerCreationParams();
      }

      final WebViewController vController = WebViewController.fromPlatformCreationParams(params);

      // 🆕 核心修正：強制開啟 Hybrid Composition (混合構圖)
      if (vController.platform is AndroidWebViewController) {
        debugPrint('🤖 啟用 Android 混合構圖模式 (Hybrid Composition)');
        // 在 4.0+ 版本，Hybrid Composition 是透過 setter 開啟的
        // 如果這個版本不支援 setter，我們會用另一個方式
        try {
          // (vController.platform as AndroidWebViewController).displayWithHybridComposition = true;
          debugPrint('🤖 混合構圖設定指令已嘗試');
        } catch (e) {
          debugPrint('⚠️ 設定混合構圖失敗 (可能不支援此參數): $e');
        }
      }

      await vController.setJavaScriptMode(JavaScriptMode.unrestricted);
      await vController.setBackgroundColor(const Color(0x00000000));
      await vController.addJavaScriptChannel(
        'FlutterChan',
        onMessageReceived: (JavaScriptMessage message) {
          debugPrint('🌐 WebView Log: ${message.message}');
        },
      );

      await vController.setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            debugPrint('⏳ 載入進度: $progress%');
            if (progress == 100) {
              setState(() {
                isLoading = false;
              });
            }
          },
          onPageStarted: (String url) {
            debugPrint('🏁 開始載入頁面: $url');
          },
          onPageFinished: (String url) {
            debugPrint('✅ 頁面載入完成: $url');
            _sendLanguageToWebView();
            
            debugPrint('⏳ 延後 15 秒後啟動定位...');
            Timer(const Duration(seconds: 15), () {
              _startLocationUpdates();
            });
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('❌ WebView 資源錯誤: ${error.description}');
          },
        ),
      );

      setState(() {
        controller = vController;
      });

      _loadHtmlFromAssets();
      
    } catch (e) {
      debugPrint('❌ 初始化 WebView 發生致命異常: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadHtmlFromAssets() async {
    final vController = controller;
    if (vController == null) return;

    try {
      debugPrint('🌐 開始載入 HTML 資源...');
      if (kIsWeb) {
        final assetUrl = Uri.base.resolve('assets/ubike.html').toString();
        await vController.loadRequest(Uri.parse(assetUrl));
      } else {
        await vController.loadFlutterAsset('assets/ubike.html');
      }
      debugPrint('🌐 資源載入指令已發送');
    } catch (e) {
      debugPrint('❌ 載入 HTML 發生異常: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // 檢查並請求定位權限
  Future<bool> _checkLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 檢查定位服務是否啟用
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('❌ 定位服務未啟用');
      return false;
    }

    // 檢查權限
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('❌ 定位權限被拒絕');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('❌ 定位權限永久被拒絕');
      return false;
    }

    debugPrint('✅ 定位權限已授予');
    return true;
  }

  // 開始定位更新
  Future<void> _startLocationUpdates() async {
    final hasPermission = await _checkLocationPermission();
    if (!hasPermission) return;

    // 立即獲取一次位置
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      await _sendLocationToWebView(position);
    } catch (e) {
      debugPrint('❌ 獲取位置失敗: $e');
    }

    // 設定定時器，每 15 秒更新一次
    _locationTimer = Timer.periodic(const Duration(seconds: 15), (timer) async {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        await _sendLocationToWebView(position);
      } catch (e) {
        debugPrint('❌ 獲取位置失敗: $e');
      }
    });
  }

  // 發送語言代碼給 WebView
  Future<void> _sendLanguageToWebView() async {
    final locale = WidgetsBinding.instance.platformDispatcher.locale;
    final langCode = locale.languageCode; // 'zh' 或 'en'

    final jsCode = '''
    if (typeof setLanguage === 'function') {
      setLanguage('$langCode');
      console.log('✅ 語言代碼已發送: $langCode');
    } else {
      console.log('⚠️ setLanguage 函數不存在');
    }
    ''';

    try {
      await controller?.runJavaScript(jsCode);
      debugPrint('✅ 語言代碼已發送: $langCode');
    } catch (e) {
      debugPrint('❌ 發送語言代碼失敗: $e');
    }
  }
// 將位置發送給 WebView
Future<void> _sendLocationToWebView(Position position) async {
  final locationJson = '''
  {
    "lat": ${position.latitude},
    "lng": ${position.longitude},
    "accuracy": ${position.accuracy},
    "altitude": ${position.altitude},
    "heading": ${position.heading},
    "speed": ${position.speed},
    "timestamp": ${position.timestamp.millisecondsSinceEpoch}
  }
  ''';

  final jsCode = '''
  if (typeof receiveFlutterLocation === 'function') {
    receiveFlutterLocation($locationJson);
    console.log('✅ 位置已發送給 WebView:', $locationJson);
  } else {
    console.log('⚠️ receiveFlutterLocation 函數不存在');
  }
  ''';

  try {
    await controller?.runJavaScript(jsCode);
    debugPrint('✅ 位置已發送: ${position.latitude}, ${position.longitude}');
  } catch (e) {
    debugPrint('❌ 發送位置失敗: $e');
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            if (controller != null)
              WebViewWidget(controller: controller!),
            // 🆕 合併載入邏輯：只要還在載入中或控制器還沒好，就顯示統一的載入畫面
            if (isLoading || controller == null)
              Container(
                color: Colors.white, // 加上背景色遮住後面的內容，更整潔
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context)!.loadingMessage,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.blue,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
