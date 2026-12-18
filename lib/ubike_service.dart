import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

/// 查詢附近站點的結果
class FetchStationsResult {
  final List<YouBikeStation> stations;
  final bool hasServiceInRegion;
  final String? message;

  const FetchStationsResult({
    required this.stations,
    required this.hasServiceInRegion,
    this.message,
  });
}

class YouBikeStation {
  final String id;
  final String name;
  final String address;
  final double lat;
  final double lng;
  final int bikes;
  final int docks;
  final bool isActive;
  final int electricBikes;
  final String lastUpdate;
  double distance;
  int walkTime;

  YouBikeStation({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
    required this.bikes,
    required this.docks,
    required this.isActive,
    this.electricBikes = 0,
    this.lastUpdate = '',
    this.distance = 0,
    this.walkTime = 0,
  });

  /// 解析官方全台 YouBike 2.0 JSON (`apis.youbike.com.tw/json/station-yb2.json`)
  factory YouBikeStation.fromYouBikeOfficialJson(Map<String, dynamic> json) {
    final district = json['district_tw']?.toString().trim() ?? '';
    final rawAddr = json['address_tw']?.toString().trim() ?? '';
    final fullAddress = (district.isNotEmpty && !rawAddr.startsWith(district))
        ? '$district $rawAddr'.trim()
        : rawAddr;

    final detail = json['available_spaces_detail'];
    final eyb = (detail is Map)
        ? (int.tryParse(detail['eyb']?.toString() ?? '0') ?? 0)
        : 0;

    return YouBikeStation(
      id: json['station_no']?.toString() ?? '',
      name: (json['name_tw']?.toString() ?? '').replaceFirst(
        RegExp(r'^YouBike2\.0[_\s-]*'),
        '',
      ),
      address: fullAddress,
      lat: double.tryParse(json['lat']?.toString() ?? '0') ?? 0,
      lng: double.tryParse(json['lng']?.toString() ?? '0') ?? 0,
      bikes: int.tryParse(json['available_spaces']?.toString() ?? '0') ?? 0,
      docks: int.tryParse(json['empty_spaces']?.toString() ?? '0') ?? 0,
      isActive: (json['status'] == 1 || json['status'] == '1'),
      electricBikes: eyb,
      lastUpdate:
          json['updated_at']?.toString() ?? json['time']?.toString() ?? '',
    );
  }

  /// 解析本地離線備援 JSON (`assets/taichung.json`)
  factory YouBikeStation.fromJson(Map<String, dynamic> json) {
    return YouBikeStation(
      id: json['sno']?.toString() ?? '',
      name: (json['sna']?.toString() ?? '').replaceFirst(
        RegExp(r'^YouBike2\.0[_\s-]*'),
        '',
      ),
      address: json['ar']?.toString() ?? '',
      lat: double.tryParse(json['lat']?.toString() ?? '0') ?? 0,
      lng: double.tryParse(json['lng']?.toString() ?? '0') ?? 0,
      bikes: int.tryParse(json['sbi']?.toString() ?? '0') ?? 0,
      docks: int.tryParse(json['bemp']?.toString() ?? '0') ?? 0,
      isActive: (json['act'] == 1 || json['act'] == '1' || json['act'] == true),
      electricBikes:
          int.tryParse(json['sbi_detail']?['eyb']?.toString() ?? '0') ?? 0,
      lastUpdate: json['mday']?.toString() ?? '',
    );
  }
}

class YouBikeService {
  /// 官方全台 YouBike 2.0 / 2.0E 即時站點 API（支援 Web CORS、無需 Token）
  static const String _officialAllTaiwanUrl =
      'https://apis.youbike.com.tw/json/station-yb2.json';

  static const Duration _cacheTtl = Duration(seconds: 30);

  List<YouBikeStation>? _allStationsCache;
  DateTime? _cacheFetchedAt;

  Future<List<YouBikeStation>> _loadAllTaiwanStations({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _allStationsCache != null &&
        _cacheFetchedAt != null &&
        DateTime.now().difference(_cacheFetchedAt!) < _cacheTtl) {
      return _allStationsCache!;
    }

    // 1. 優先讀取官方全台 YouBike 2.0 即時 API（跨 Web / iOS / Android 一致可用）
    try {
      final response = await http
          .get(Uri.parse(_officialAllTaiwanUrl))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(utf8.decode(response.bodyBytes));
        final parsed = <YouBikeStation>[];
        for (final item in data) {
          if (item is Map<String, dynamic>) {
            final station = YouBikeStation.fromYouBikeOfficialJson(item);
            if (station.lat != 0 && station.lng != 0) {
              parsed.add(station);
            }
          }
        }
        if (parsed.isNotEmpty) {
          _allStationsCache = parsed;
          _cacheFetchedAt = DateTime.now();
          return parsed;
        }
      }
    } catch (e) {
      debugPrint('❌ 官方全台 YouBike API 抓取失敗: $e');
    }

    // 2. 若網路異常，回傳舊快取（若曾成功抓取過）
    if (_allStationsCache != null && _allStationsCache!.isNotEmpty) {
      return _allStationsCache!;
    }

    // 3. 最後備援：本地台中市離線資料
    try {
      debugPrint('📦 嘗試載入本地備援資料...');
      final String localData = await rootBundle.loadString(
        'assets/taichung.json',
      );
      final dynamic decoded = json.decode(localData);
      final List<dynamic> data =
          (decoded is Map && decoded.containsKey('retVal'))
          ? decoded['retVal']
          : (decoded is List ? decoded : []);
      return data
          .whereType<Map<String, dynamic>>()
          .map(YouBikeStation.fromJson)
          .toList();
    } catch (e) {
      debugPrint('❌ 本地備援載入失敗: $e');
      return const [];
    }
  }

  Future<FetchStationsResult> fetchStations({
    required double centerLat,
    required double centerLng,
    double radiusInMeters = 1000,
  }) async {
    final allStations = await _loadAllTaiwanStations();
    if (allStations.isEmpty) {
      return const FetchStationsResult(
        stations: [],
        hasServiceInRegion: false,
        message: '目前無法取得 YouBike 站點資料，請稍後再試',
      );
    }

    final nearby = <YouBikeStation>[];
    double minDistance = double.infinity;

    for (final s in allStations) {
      final dist = _calculateDistance(centerLat, centerLng, s.lat, s.lng);
      if (dist < minDistance) {
        minDistance = dist;
      }
      if (dist <= radiusInMeters) {
        s.distance = dist;
        s.walkTime = (dist / 75).ceil();
        nearby.add(s);
      }
    }

    if (nearby.isEmpty) {
      final hasWithin5Km = minDistance <= 5000;
      return FetchStationsResult(
        stations: const [],
        hasServiceInRegion: hasWithin5Km,
        message: hasWithin5Km
            ? '附近 ${(radiusInMeters / 1000).toStringAsFixed(1)} 公里內暫無站點，可移動地圖再搜尋'
            : '目前該地區沒有 YouBike 站點',
      );
    }

    nearby.sort((a, b) => a.distance.compareTo(b.distance));
    return FetchStationsResult(
      stations: nearby.take(60).toList(),
      hasServiceInRegion: true,
    );
  }

  /// 關鍵字搜尋全台站點：比對站名與地址，含「台／臺」正規化。
  /// [centerLat]、[centerLng] 有提供時，順便算出距離與步行時間供資訊卡片顯示，
  /// 並以距離由近到遠排序；未提供時以站名符合程度排序。
  Future<List<YouBikeStation>> searchStationsByKeyword(
    String keyword, {
    double? centerLat,
    double? centerLng,
    int limit = 30,
  }) async {
    final String query = _normalizeForSearch(keyword);
    if (query.isEmpty) return const [];

    final allStations = await _loadAllTaiwanStations();
    if (allStations.isEmpty) return const [];

    // 每個站點給一個符合分數：站名開頭符合最高，其次站名包含，再其次地址包含
    final scored = <({YouBikeStation station, int score})>[];
    for (final station in allStations) {
      final String name = _normalizeForSearch(station.name);
      final String address = _normalizeForSearch(station.address);
      int score = -1;
      if (name.startsWith(query)) {
        score = 3;
      } else if (name.contains(query)) {
        score = 2;
      } else if (address.contains(query)) {
        score = 1;
      }
      if (score < 0) continue;

      // 有使用者位置時補上距離，資訊卡片才不會顯示 0 公尺
      if (centerLat != null && centerLng != null) {
        final double dist = _calculateDistance(
          centerLat,
          centerLng,
          station.lat,
          station.lng,
        );
        station.distance = dist;
        station.walkTime = (dist / 75).ceil();
      }
      scored.add((station: station, score: score));
    }

    scored.sort((a, b) {
      final int byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      if (centerLat != null && centerLng != null) {
        return a.station.distance.compareTo(b.station.distance);
      }
      return a.station.name.compareTo(b.station.name);
    });

    return scored.take(limit).map((e) => e.station).toList();
  }

  /// 依單一站點 ID 強制抓取最新即時車況（供卡片內「即時更新」使用）
  Future<YouBikeStation?> fetchStationById(
    String stationId, {
    double? centerLat,
    double? centerLng,
    bool forceRefresh = true,
  }) async {
    final allStations = await _loadAllTaiwanStations(
      forceRefresh: forceRefresh,
    );
    for (final s in allStations) {
      if (s.id == stationId) {
        if (centerLat != null && centerLng != null) {
          final dist = _calculateDistance(centerLat, centerLng, s.lat, s.lng);
          s.distance = dist;
          s.walkTime = (dist / 75).ceil();
        }
        return s;
      }
    }
    return null;
  }

  /// 依多筆站點 ID 取得最新站點資料（供「我的收藏」清單使用）
  Future<List<YouBikeStation>> fetchStationsByIds(
    Set<String> ids, {
    double? centerLat,
    double? centerLng,
    bool forceRefresh = false,
  }) async {
    if (ids.isEmpty) return const [];
    final allStations = await _loadAllTaiwanStations(
      forceRefresh: forceRefresh,
    );
    final result = <YouBikeStation>[];
    for (final s in allStations) {
      if (ids.contains(s.id)) {
        if (centerLat != null && centerLng != null) {
          final dist = _calculateDistance(centerLat, centerLng, s.lat, s.lng);
          s.distance = dist;
          s.walkTime = (dist / 75).ceil();
        }
        result.add(s);
      }
    }
    if (centerLat != null && centerLng != null) {
      result.sort((a, b) => a.distance.compareTo(b.distance));
    } else {
      result.sort((a, b) => a.name.compareTo(b.name));
    }
    return result;
  }

  /// 搜尋比對前的正規化：「臺」統一成「台」、去除空白、英文轉小寫，
  /// 讓使用者打「台中車站」或「臺中車站」都找得到。
  String _normalizeForSearch(String text) {
    return text
        .replaceAll('臺', '台')
        .replaceAll(RegExp(r'\s+'), '')
        .toLowerCase();
  }

  double _calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double p = 0.017453292519943295;
    final double a =
        0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lng2 - lng1) * p)) / 2;
    return 12742 * asin(sqrt(a)) * 1000;
  }
}
