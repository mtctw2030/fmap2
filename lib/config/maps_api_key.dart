import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 編譯參數注入的 API Key（若設定 --dart-define=GOOGLE_MAPS_API_KEY=... 則優先使用）
const String _envGoogleMapsApiKey = String.fromEnvironment(
  'GOOGLE_MAPS_API_KEY',
  defaultValue: '',
);

/// 預設內建 API Key 的 XOR + Base64 編碼字串（避免明文直接暴露於原始碼）
const String _obfuscatedApiKey =
    'JyQbEWFUNBY7AStqPB8TY0BgekcjXS05fm4tOFEhExwoPUBjWlQK';
const String _obfuscationMask = 'fmap2-ubike-key-2026';

/// 還原經 XOR + Base64 編碼的預設 API Key
String _decodeObfuscatedApiKey() {
  if (_obfuscatedApiKey.isEmpty) return '';
  try {
    final encrypted = base64Decode(_obfuscatedApiKey);
    final mask = utf8.encode(_obfuscationMask);
    final decoded = List<int>.generate(
      encrypted.length,
      (i) => encrypted[i] ^ mask[i % mask.length],
    );
    return utf8.decode(decoded);
  } catch (_) {
    return '';
  }
}

/// 預設 Google Maps API Key（優先讀取編譯參數，否則還原內建編碼金鑰）
String get defaultGoogleMapsApiKey =>
    _envGoogleMapsApiKey.isNotEmpty ? _envGoogleMapsApiKey : _decodeObfuscatedApiKey();

const MethodChannel _mapsConfigChannel = MethodChannel('com.mtc98.ubikemap/maps_config');

/// 在 iOS 端建立 GoogleMap 之前，將 API Key 傳遞給原生層初始化 GMSServices
Future<void> configureNativeMapsApiKey() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }
  final apiKey = defaultGoogleMapsApiKey.trim();
  if (apiKey.isEmpty) {
    return;
  }
  try {
    await _mapsConfigChannel.invokeMethod<void>('setMapsApiKey', apiKey);
  } catch (e) {
    debugPrint('設定 iOS Google Maps API Key 失敗: $e');
  }
}
