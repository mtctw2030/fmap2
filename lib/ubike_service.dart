import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

/// 支援 YouBike 的城市定義
class YouBikeCity {
  final String code;
  final String nameZh;
  final double centerLat;
  final double centerLng;
  final double maxKm;

  const YouBikeCity({
    required this.code,
    required this.nameZh,
    required this.centerLat,
    required this.centerLng,
    required this.maxKm,
  });
}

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

  factory YouBikeStation.fromJson(Map<String, dynamic> json) {
    return YouBikeStation(
      id: json['sno']?.toString() ?? '',
      name: (json['sna']?.toString() ?? '')
          .replaceFirst(RegExp(r'^YouBike2\.0[_\s-]*'), ''),
      address: json['ar']?.toString() ?? '',
      lat: double.tryParse(json['lat']?.toString() ?? '0') ?? 0,
      lng: double.tryParse(json['lng']?.toString() ?? '0') ?? 0,
      bikes: int.tryParse(json['sbi']?.toString() ?? '0') ?? 0,
      docks: int.tryParse(json['bemp']?.toString() ?? '0') ?? 0,
      isActive:
          (json['act'] == 1 || json['act'] == '1' || json['act'] == true),
      electricBikes:
          int.tryParse(json['sbi_detail']?['eyb']?.toString() ?? '0') ?? 0,
      lastUpdate: json['mday']?.toString() ?? '',
    );
  }
}

class _CityCacheEntry {
  final List<YouBikeStation> stations;
  final DateTime fetchedAt;

  const _CityCacheEntry({
    required this.stations,
    required this.fetchedAt,
  });
}

class YouBikeService {
  final String clientId = 'mtc98tw-2489a077-266b-405b';
  final String clientSecret = '470bbd26-ca14-4a30-95d7-431ce5dc66e3';
  String _accessToken = '';

  final Map<String, _CityCacheEntry> _cityCache = {};
  static const Duration _cacheTtl = Duration(seconds: 30);

  /// 全台有提供 YouBike（TDX 公共自行車）的主要縣市
  static const List<YouBikeCity> _youBikeCities = [
    YouBikeCity(code: 'Taipei', nameZh: '台北市', centerLat: 25.0330, centerLng: 121.5654, maxKm: 25),
    YouBikeCity(code: 'NewTaipei', nameZh: '新北市', centerLat: 25.0120, centerLng: 121.4654, maxKm: 55),
    YouBikeCity(code: 'Taoyuan', nameZh: '桃園市', centerLat: 24.9936, centerLng: 121.3010, maxKm: 45),
    YouBikeCity(code: 'Hsinchu', nameZh: '新竹市', centerLat: 24.8138, centerLng: 120.9675, maxKm: 25),
    YouBikeCity(code: 'HsinchuCounty', nameZh: '新竹縣', centerLat: 24.8387, centerLng: 121.0177, maxKm: 45),
    YouBikeCity(code: 'MiaoliCounty', nameZh: '苗栗縣', centerLat: 24.5602, centerLng: 120.8214, maxKm: 45),
    YouBikeCity(code: 'Taichung', nameZh: '台中市', centerLat: 24.1477, centerLng: 120.6736, maxKm: 55),
    YouBikeCity(code: 'Chiayi', nameZh: '嘉義市', centerLat: 23.4801, centerLng: 120.4491, maxKm: 25),
    YouBikeCity(code: 'ChiayiCounty', nameZh: '嘉義縣', centerLat: 23.4518, centerLng: 120.2555, maxKm: 50),
    YouBikeCity(code: 'Tainan', nameZh: '台南市', centerLat: 22.9997, centerLng: 120.2270, maxKm: 50),
    YouBikeCity(code: 'Kaohsiung', nameZh: '高雄市', centerLat: 22.6273, centerLng: 120.3014, maxKm: 55),
    YouBikeCity(code: 'PingtungCounty', nameZh: '屏東縣', centerLat: 22.6762, centerLng: 120.4929, maxKm: 55),
    YouBikeCity(code: 'TaitungCounty', nameZh: '台東縣', centerLat: 22.7583, centerLng: 121.1444, maxKm: 55),
  ];

  Future<bool> _ensureToken() async {
    if (_accessToken.isNotEmpty) return true;

    try {
      final tokenUrl = Uri.parse(
        'https://tdx.transportdata.tw/auth/realms/TDXConnect/protocol/openid-connect/token',
      );
      final response = await http.post(
        tokenUrl,
        headers: {'content-type': 'application/x-www-form-urlencoded'},
        body: {
          'grant_type': 'client_credentials',
          'client_id': clientId,
          'client_secret': clientSecret,
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _accessToken = data['access_token'];
        return true;
      }
    } catch (e) {
      debugPrint('❌ 取得 Token 發生錯誤: $e');
    }
    return false;
  }

  List<YouBikeCity> _findNearbyCities(double lat, double lng) {
    final matches = <MapEntry<YouBikeCity, double>>[];
    for (final city in _youBikeCities) {
      final distKm = _calculateDistance(lat, lng, city.centerLat, city.centerLng) / 1000.0;
      if (distKm <= city.maxKm) {
        matches.add(MapEntry(city, distKm));
      }
    }
    matches.sort((a, b) => a.value.compareTo(b.value));
    // 最多同時查詢距離最近的 2 個城市（例如雙北或新竹縣市交界）
    return matches.take(2).map((e) => e.key).toList();
  }

  Future<List<YouBikeStation>> _fetchCityStations(YouBikeCity city) async {
    final cached = _cityCache[city.code];
    if (cached != null && DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.stations;
    }

    final stations = <YouBikeStation>[];
    bool tdxSuccess = false;

    if (await _ensureToken()) {
      try {
        final stationUrl =
            'https://tdx.transportdata.tw/api/basic/v2/Bike/Station/City/${city.code}?\$format=JSON';
        final availUrl =
            'https://tdx.transportdata.tw/api/basic/v2/Bike/Availability/City/${city.code}?\$format=JSON';

        final responses = await Future.wait([
          http
              .get(Uri.parse(stationUrl),
                  headers: {'authorization': 'Bearer $_accessToken'})
              .timeout(const Duration(seconds: 8)),
          http
              .get(Uri.parse(availUrl),
                  headers: {'authorization': 'Bearer $_accessToken'})
              .timeout(const Duration(seconds: 8)),
        ]);

        if (responses[0].statusCode == 200 && responses[1].statusCode == 200) {
          final List<dynamic> stationData =
              json.decode(utf8.decode(responses[0].bodyBytes));
          final List<dynamic> availData =
              json.decode(utf8.decode(responses[1].bodyBytes));

          final Map<String, dynamic> availMap = {
            for (var item in availData)
              item['StationUID']?.toString() ?? '': item
          };

          for (var sJson in stationData) {
            final uid = sJson['StationUID']?.toString() ?? '';
            final aJson = availMap[uid] ?? {};
            final bool isActive = (aJson['ServiceStatus'] == 1);

            if (isActive) {
              stations.add(YouBikeStation(
                id: uid,
                name: (sJson['StationName']?['Zh_tw']?.toString() ?? '')
                    .replaceFirst(RegExp(r'^YouBike2\.0[_\s-]*'), ''),
                address: sJson['StationAddress']?['Zh_tw']?.toString() ?? '',
                lat: double.tryParse(
                        sJson['StationPosition']?['PositionLat']?.toString() ?? '0') ??
                    0,
                lng: double.tryParse(
                        sJson['StationPosition']?['PositionLon']?.toString() ?? '0') ??
                    0,
                bikes: int.tryParse(
                        aJson['AvailableRentBikes']?.toString() ?? '0') ??
                    0,
                docks: int.tryParse(
                        aJson['AvailableReturnBikes']?.toString() ?? '0') ??
                    0,
                isActive: isActive,
                electricBikes: int.tryParse(
                        aJson['AvailableRentBikesDetail']?['ElectricBikes']
                                ?.toString() ??
                            '0') ??
                    0,
                lastUpdate: aJson['UpdateTime']?.toString() ?? '',
              ));
            }
          }
          tdxSuccess = true;
        }
      } catch (e) {
        debugPrint('❌ TDX API (${city.code}) 抓取失敗: $e');
      }
    }

    // 僅台中市保留本地 JSON 備援
    if ((!tdxSuccess || stations.isEmpty) && city.code == 'Taichung') {
      try {
        debugPrint('📦 嘗試載入台中市本地備援資料...');
        final String localData =
            await rootBundle.loadString('assets/taichung.json');
        final dynamic decoded = json.decode(localData);
        final List<dynamic> data = (decoded is Map && decoded.containsKey('retVal'))
            ? decoded['retVal']
            : (decoded is List ? decoded : []);
        stations.addAll(data.map((json) => YouBikeStation.fromJson(json)));
      } catch (e) {
        debugPrint('❌ 本地備援載入失敗: $e');
      }
    }

    if (stations.isNotEmpty) {
      _cityCache[city.code] = _CityCacheEntry(
        stations: stations,
        fetchedAt: DateTime.now(),
      );
    }

    return stations;
  }

  Future<FetchStationsResult> fetchStations({
    required double centerLat,
    required double centerLng,
    double radiusInMeters = 1000,
  }) async {
    final targetCities = _findNearbyCities(centerLat, centerLng);
    if (targetCities.isEmpty) {
      return const FetchStationsResult(
        stations: [],
        hasServiceInRegion: false,
        message: '目前該地區沒有 YouBike 服務',
      );
    }

    final cityResults = await Future.wait(
      targetCities.map(_fetchCityStations),
    );
    final allStations = <YouBikeStation>[
      for (final list in cityResults) ...list,
    ];

    if (allStations.isEmpty) {
      return const FetchStationsResult(
        stations: [],
        hasServiceInRegion: false,
        message: '目前該地區沒有 YouBike 站點資訊',
      );
    }

    for (var s in allStations) {
      s.distance = _calculateDistance(centerLat, centerLng, s.lat, s.lng);
      s.walkTime = (s.distance / 75).ceil();
    }

    allStations.sort((a, b) => a.distance.compareTo(b.distance));
    final nearby =
        allStations.where((s) => s.distance <= radiusInMeters).take(60).toList();

    if (nearby.isEmpty) {
      final hasWithin5Km = allStations.first.distance <= 5000;
      return FetchStationsResult(
        stations: const [],
        hasServiceInRegion: hasWithin5Km,
        message: hasWithin5Km
            ? '附近 ${(radiusInMeters / 1000).toStringAsFixed(1)} 公里內暫無站點，可移動地圖再搜尋'
            : '目前該地區沒有 YouBike 站點',
      );
    }

    return FetchStationsResult(
      stations: nearby,
      hasServiceInRegion: true,
    );
  }

  double _calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    const double p = 0.017453292519943295;
    final double a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lng2 - lng1) * p)) / 2;
    return 12742 * asin(sqrt(a)) * 1000;
  }
}
