import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'ubike_service.dart';
import 'marker_helper.dart';
import 'widgets/station_detail_card.dart';

enum _MarkerSizeTier { small, medium, large }

class _StationIconSet {
  final BitmapDescriptor green;
  final BitmapDescriptor yellow;
  final BitmapDescriptor orange;
  final BitmapDescriptor red;

  const _StationIconSet({
    required this.green,
    required this.yellow,
    required this.orange,
    required this.red,
  });
}

class NativeMapView extends StatefulWidget {
  final bool canRequestLocation;

  const NativeMapView({super.key, this.canRequestLocation = true});

  @override
  State<NativeMapView> createState() => _NativeMapViewState();
}

class _NativeMapViewState extends State<NativeMapView> {
  final Completer<GoogleMapController> _controller =
      Completer<GoogleMapController>();
  final YouBikeService _ubikeService = YouBikeService();

  Set<Marker> _markers = {};
  List<YouBikeStation> _displayedStations = [];
  YouBikeStation? _selectedStation;
  double _currentZoom = 13.0;
  _MarkerSizeTier _currentSizeTier = _MarkerSizeTier.large;

  // 文字搜尋框相關狀態
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounceTimer; // 輸入停頓後才搜尋，避免每打一字就查一次
  List<YouBikeStation> _searchResults = [];
  bool _isSearching = false;
  bool _showSearchResults = false;
  double? _lastKnownLat; // 最近一次定位緯度，供搜尋結果算距離
  double? _lastKnownLng; // 最近一次定位經度
  String? _statusMessage;
  bool _hasServiceInRegion = true;
  bool _isLoading = true;
  bool _isSupported = true;
  bool _iconsReady = false;
  bool _locationStarted = false;
  bool _hasLocationPermission = false;

  // 三種尺寸（大 / 中 / 小）圖標快取
  final Map<_MarkerSizeTier, _StationIconSet> _iconSets = {};

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(24.147736, 120.673648), // 台中市中心
    zoom: 13,
  );

  @override
  void initState() {
    super.initState();
    _initIcons().then((_) {
      _iconsReady = true;
      // 檢查平台支援度
      if (!kIsWeb && Platform.isMacOS) {
        if (mounted) {
          setState(() {
            _isSupported = false;
            _isLoading = false;
          });
        }
      } else {
        _maybeStartLocation();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant NativeMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.canRequestLocation && widget.canRequestLocation) {
      _maybeStartLocation();
    }
  }

  void _maybeStartLocation() {
    if (!_iconsReady || _locationStarted || !widget.canRequestLocation) return;
    _locationStarted = true;
    _determinePosition();
  }

  Future<void> _initIcons() async {
    // 根據平台設定基準大小（大：100%、中：小 1/3 約 67%、小：小一半 50%）
    final double baseSize = kIsWeb ? 120.0 : 100.0;
    final sizes = <_MarkerSizeTier, double>{
      _MarkerSizeTier.large: baseSize,
      _MarkerSizeTier.medium: (baseSize * 2 / 3).roundToDouble(),
      _MarkerSizeTier.small: (baseSize * 0.5).roundToDouble(),
    };

    for (final entry in sizes.entries) {
      final double size = entry.value;
      final icons = await Future.wait([
        MarkerHelper.getBikeIcon(const Color(0xFF34A853), size),
        MarkerHelper.getBikeIcon(const Color(0xFFFBBC04), size),
        MarkerHelper.getBikeIcon(const Color(0xFFF29900), size),
        MarkerHelper.getBikeIcon(const Color(0xFFD93025), size),
      ]);
      _iconSets[entry.key] = _StationIconSet(
        green: icons[0],
        yellow: icons[1],
        orange: icons[2],
        red: icons[3],
      );
    }
  }

  /// 混合策略：先依站點數量決定基準尺寸（1-9 原大小、10-25 小 1/3、26+ 小一半），
  /// 再依使用者雙指縮放層級自動放大方便點擊。
  _MarkerSizeTier _resolveSizeTier(int stationCount, double zoom) {
    _MarkerSizeTier tier;
    if (stationCount <= 9) {
      tier = _MarkerSizeTier.large;
    } else if (stationCount <= 25) {
      tier = _MarkerSizeTier.medium;
    } else {
      tier = _MarkerSizeTier.small;
    }

    // 雙指放大看街口時逐步放大圖示，方便點擊
    if (zoom >= 17.0) {
      return _MarkerSizeTier.large;
    }
    if (zoom >= 15.8 && tier == _MarkerSizeTier.small) {
      return _MarkerSizeTier.medium;
    }
    if (zoom < 13.5 && stationCount > 9) {
      return _MarkerSizeTier.small;
    }
    return tier;
  }

  void _refreshMarkersForZoom() {
    if (_displayedStations.isEmpty) return;
    final nextTier = _resolveSizeTier(_displayedStations.length, _currentZoom);
    if (nextTier == _currentSizeTier) return;
    setState(() {
      _currentSizeTier = nextTier;
      _markers = _displayedStations.map(_buildMarker).toSet();
    });
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (mounted) {
      setState(() {
        _hasLocationPermission = true;
      });
    }

    final position = await Geolocator.getCurrentPosition().catchError((e) {
      debugPrint('Error getting position: $e');
      return Position(
        latitude: 24.147736,
        longitude: 120.673648,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        heading: 0,
        speed: 0,
        speedAccuracy: 0,
        altitudeAccuracy: 0,
        headingAccuracy: 0,
      );
    });

    // 記住最近位置，文字搜尋結果才能顯示距離（accuracy 為 0 是定位失敗的預設值，不採用）
    if (position.accuracy != 0) {
      _lastKnownLat = position.latitude;
      _lastKnownLng = position.longitude;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }

    if (_isSupported) {
      final double targetZoom = position.accuracy == 0 ? 13 : 16;
      _currentZoom = targetZoom;
      final GoogleMapController controller = await _controller.future;
      controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(position.latitude, position.longitude),
            zoom: targetZoom,
          ),
        ),
      );
    }

    _fetchUbikeStations(position.latitude, position.longitude);
  }

  Future<void> _fetchUbikeStations(double lat, double lng) async {
    final result = await _ubikeService.fetchStations(
      centerLat: lat,
      centerLng: lng,
      radiusInMeters: 1000, // 搜尋 1 公里內
    );

    if (!mounted) return;

    setState(() {
      _selectedStation = null;
      _statusMessage = result.message;
      _hasServiceInRegion = result.hasServiceInRegion;
      _displayedStations = result.stations;
      _currentSizeTier = _resolveSizeTier(
        _displayedStations.length,
        _currentZoom,
      );
      _markers = _displayedStations.map(_buildMarker).toSet();
    });
  }

  /// 建立單一站點的 marker。
  /// 資訊卡片已打開時忽略其他 marker 的點擊，避免誤觸切換到別台站點；
  /// 要看別台，請先關閉卡片（點卡片外任意處或右上角 ✕）再點。
  Marker _buildMarker(YouBikeStation s) {
    return Marker(
      markerId: MarkerId(s.id),
      position: LatLng(s.lat, s.lng),
      onTap: () {
        if (_selectedStation != null) return; // 卡片開啟中，不切換站點
        setState(() {
          _selectedStation = s;
        });
      },
      icon: _getStationIcon(s),
    );
  }

  /// 文字搜尋：輸入停頓 350 毫秒後才查，避免每打一字就跑一次全台比對
  void _onSearchTextChanged(String text) {
    _searchDebounceTimer?.cancel();
    if (text.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _showSearchResults = false;
        _isSearching = false;
      });
      return;
    }
    // 先讓清除按鈕（✕）即時出現
    setState(() {});
    _searchDebounceTimer = Timer(
      const Duration(milliseconds: 350),
      () => _searchByKeyword(text),
    );
  }

  /// 依關鍵字搜尋全台站點並顯示結果清單
  Future<void> _searchByKeyword(String keyword) async {
    if (keyword.trim().isEmpty) return;
    setState(() {
      _isSearching = true;
      _showSearchResults = true;
    });

    final results = await _ubikeService.searchStationsByKeyword(
      keyword,
      centerLat: _lastKnownLat,
      centerLng: _lastKnownLng,
    );

    if (!mounted) return;
    // 使用者已改字或清空時，丟棄這次過期的結果
    if (_searchController.text.trim() != keyword.trim()) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
      _showSearchResults = true;
    });
  }

  /// 點選搜尋結果：地圖移到該站、確保 marker 存在，並打開資訊卡片
  Future<void> _selectSearchResult(YouBikeStation station) async {
    _searchFocusNode.unfocus();
    setState(() {
      _showSearchResults = false;
      _statusMessage = null;
      if (!_displayedStations.any((s) => s.id == station.id)) {
        _displayedStations = [..._displayedStations, station];
      }
      _currentZoom = 16.5;
      _currentSizeTier = _resolveSizeTier(
        _displayedStations.length,
        _currentZoom,
      );
      _markers = _displayedStations.map(_buildMarker).toSet();
      _selectedStation = station;
    });

    if (!_isSupported) return;
    final controller = await _controller.future;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: LatLng(station.lat, station.lng), zoom: 16.5),
      ),
    );
  }

  /// 清除搜尋文字與結果
  void _clearSearch() {
    _searchDebounceTimer?.cancel();
    _searchController.clear();
    setState(() {
      _searchResults = [];
      _showSearchResults = false;
      _isSearching = false;
    });
  }

  BitmapDescriptor _getStationIcon(YouBikeStation s) {
    final iconSet =
        _iconSets[_currentSizeTier] ?? _iconSets[_MarkerSizeTier.large];
    if (iconSet == null) return BitmapDescriptor.defaultMarker;
    if (!s.isActive || s.docks == 0) {
      return iconSet.red;
    }
    if (s.bikes == 0) {
      return iconSet.yellow;
    }
    if (s.bikes <= 2 || s.docks <= 2) {
      return iconSet.orange;
    }
    return iconSet.green;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 鍵盤彈出時不擠壓地圖與底部卡片，搜尋框固定在上方，版面不會壞
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          if (_isSupported)
            GoogleMap(
              mapType: MapType.normal,
              initialCameraPosition: _initialPosition,
              myLocationEnabled: _hasLocationPermission,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (GoogleMapController controller) {
                _controller.complete(controller);
              },
              onCameraMove: (CameraPosition position) {
                _currentZoom = position.zoom;
              },
              onCameraIdle: _refreshMarkersForZoom,
              onTap: (_) {
                _searchFocusNode.unfocus();
                if (_selectedStation != null || _showSearchResults) {
                  setState(() {
                    _selectedStation = null;
                    _showSearchResults = false;
                  });
                }
              },
              markers: _markers,
            )
          else
            Container(
              color: Colors.grey[200],
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 100,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'macOS 暫時不支援原生地圖',
                      style: GoogleFonts.notoSansTc(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text('請在手機 Android/iOS 或 Web 上測試喔！'),
                  ],
                ),
              ),
            ),

          if (_isLoading)
            Container(
              color: Colors.white.withAlpha(204),
              child: const Center(child: CircularProgressIndicator()),
            ),

          // 無 YouBike 或無鄰近站點提示訊息（排在搜尋框下方，避免重疊）
          if (_statusMessage != null && !_isLoading && !_showSearchResults)
            Positioned(
              top: 92,
              left: 16,
              right: 16,
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: PointerInterceptor(
                      child: Material(
                        color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _hasServiceInRegion
                              ? const Color(0xFFFFFBEB)
                              : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _hasServiceInRegion
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFFFECACA),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(28),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _hasServiceInRegion
                                  ? Icons.info_outline_rounded
                                  : Icons.directions_bike_outlined,
                              color: _hasServiceInRegion
                                  ? const Color(0xFFB45309)
                                  : const Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _statusMessage!,
                                style: GoogleFonts.notoSansTc(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _hasServiceInRegion
                                      ? const Color(0xFF92400E)
                                      : const Color(0xFF991B1B),
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _statusMessage = null;
                                });
                              },
                              child: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: _hasServiceInRegion
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                  ),
                ),
              ),
            ),

          // 上方文字搜尋框：可打站名或地址關鍵字搜尋全台站點
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                // heightFactor: 1 讓 Center 高度只包住內容，不會把搜尋框推到畫面中央
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: PointerInterceptor(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            elevation: 6,
                          borderRadius: BorderRadius.circular(28),
                          color: Colors.white,
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocusNode,
                            textInputAction: TextInputAction.search,
                            onChanged: _onSearchTextChanged,
                            onSubmitted: _searchByKeyword,
                            decoration: InputDecoration(
                              hintText: '搜尋站名或地址（例：台中車站）',
                              hintStyle: GoogleFonts.notoSansTc(
                                color: const Color(0xFF94A3B8),
                              ),
                              prefixIcon: const Icon(
                                Icons.search,
                                color: Colors.blue,
                              ),
                              suffixIcon: _isSearching
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    )
                                  : (_searchController.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear),
                                            onPressed: _clearSearch,
                                          )
                                        : null),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),

                        // 搜尋結果清單
                        if (_showSearchResults) ...[
                          const SizedBox(height: 8),
                          Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.white,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                // 最多佔畫面高度 45%，鍵盤彈出時清單仍看得到
                                maxHeight:
                                    MediaQuery.of(context).size.height * 0.45,
                              ),
                              child: _isSearching
                                  ? const Padding(
                                      padding: EdgeInsets.all(20),
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    )
                                  : (_searchResults.isEmpty
                                        ? Padding(
                                            padding: const EdgeInsets.all(20),
                                            child: Text(
                                              '找不到符合的站點，換個關鍵字試試',
                                              style: GoogleFonts.notoSansTc(
                                                color: const Color(0xFF64748B),
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            shrinkWrap: true,
                                            padding: EdgeInsets.zero,
                                            itemCount: _searchResults.length,
                                            separatorBuilder:
                                                (context, index) =>
                                                    const Divider(height: 1),
                                            itemBuilder: (context, index) {
                                              final station =
                                                  _searchResults[index];
                                              return ListTile(
                                                leading: const Icon(
                                                  Icons.directions_bike,
                                                  color: Colors.blue,
                                                ),
                                                title: Text(
                                                  station.name,
                                                  style: GoogleFonts.notoSansTc(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                subtitle: Text(
                                                  station.address,
                                                  style: GoogleFonts.notoSansTc(
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                                trailing: Text(
                                                  '可借 ${station.bikes} · 可還 ${station.docks}',
                                                  style: GoogleFonts.notoSansTc(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(
                                                      0xFF334155,
                                                    ),
                                                  ),
                                                ),
                                                onTap: () =>
                                                    _selectSearchResult(
                                                      station,
                                                    ),
                                              );
                                            },
                                          )),
                            ),
                          ),
                        ],
                      ],
                    ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 資訊卡片開啟時的透明遮罩：擋住地圖與搜尋框的點擊，
          // 避免誤觸其他單車 marker 切換資訊；點遮罩任意處關閉卡片。
          // 遮罩排在底部控制區（卡片）之前，確保卡片永遠在最上層可操作。
          if (_selectedStation != null)
            Positioned.fill(
              child: PointerInterceptor(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() {
                      _selectedStation = null;
                    });
                  },
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
            ),

          // 底部控制區：定位按鈕永遠排在站點卡片或搜尋按鈕上方，避免任何螢幕或字體大小下重疊
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 定位按鈕（固定在卡片／搜尋按鈕正上方右側，留出安全間距）
                    Padding(
                      padding: const EdgeInsets.only(right: 16, bottom: 12),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: PointerInterceptor(
                          child: FloatingActionButton(
                            mini: true,
                            onPressed: _determinePosition,
                            backgroundColor: Colors.white,
                            child: const Icon(
                              Icons.my_location,
                              color: Colors.blue,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 未選取站點時顯示搜尋按鈕；已選取時顯示站點詳細卡片
                    if (_selectedStation == null)
                      Center(
                        child: PointerInterceptor(
                          child: ElevatedButton.icon(
                          onPressed: () async {
                            if (!_isSupported) return;
                            _searchFocusNode.unfocus(); // 收起鍵盤與搜尋結果
                            setState(() {
                              _showSearchResults = false;
                            });
                            final controller = await _controller.future;
                            final center = await controller.getVisibleRegion();
                            final lat =
                                (center.northeast.latitude +
                                    center.southwest.latitude) /
                                2;
                            final lng =
                                (center.northeast.longitude +
                                    center.southwest.longitude) /
                                2;
                            _fetchUbikeStations(lat, lng);
                          },
                          icon: const Icon(Icons.search),
                          label: Text(
                            '🔍 搜尋此區域站點',
                            style: GoogleFonts.notoSansTc(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(40),
                            ),
                            elevation: 8,
                          ),
                        ),
                        ),
                      )
                    else
                      PointerInterceptor(
                        child: StationDetailCard(
                          station: _selectedStation!,
                          onClose: () {
                            setState(() {
                              _selectedStation = null;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
