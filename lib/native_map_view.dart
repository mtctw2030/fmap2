import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'ubike_service.dart';
import 'marker_helper.dart';
import 'widgets/station_detail_card.dart';

class NativeMapView extends StatefulWidget {
  final bool canRequestLocation;

  const NativeMapView({
    super.key,
    this.canRequestLocation = true,
  });

  @override
  State<NativeMapView> createState() => _NativeMapViewState();
}

class _NativeMapViewState extends State<NativeMapView> {
  final Completer<GoogleMapController> _controller = Completer<GoogleMapController>();
  final YouBikeService _ubikeService = YouBikeService();
  
  Set<Marker> _markers = {};
  YouBikeStation? _selectedStation;
  String? _statusMessage;
  bool _hasServiceInRegion = true;
  bool _isLoading = true;
  bool _isSupported = true;
  bool _iconsReady = false;
  bool _locationStarted = false;
  bool _hasLocationPermission = false;

  // 圖標快取
  BitmapDescriptor? _iconGreen;
  BitmapDescriptor? _iconYellow;
  BitmapDescriptor? _iconOrange;
  BitmapDescriptor? _iconRed;
  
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
    // 根據平台調整圖標大小，Web 需要大一點
    final double size = kIsWeb ? 120.0 : 100.0; 
    _iconGreen = await MarkerHelper.getBikeIcon(const Color(0xFF34A853), size);
    _iconYellow = await MarkerHelper.getBikeIcon(const Color(0xFFFBBC04), size);
    _iconOrange = await MarkerHelper.getBikeIcon(const Color(0xFFF29900), size);
    _iconRed = await MarkerHelper.getBikeIcon(const Color(0xFFD93025), size);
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

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }

    if (_isSupported) {
      final GoogleMapController controller = await _controller.future;
      controller.animateCamera(CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: position.accuracy == 0 ? 13 : 16,
        ),
      ));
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
      _markers = result.stations.map((s) => Marker(
        markerId: MarkerId(s.id),
        position: LatLng(s.lat, s.lng),
        onTap: () {
          setState(() {
            _selectedStation = s;
          });
        },
        icon: _getStationIcon(s),
      )).toSet();
    });
  }

  BitmapDescriptor _getStationIcon(YouBikeStation s) {
    if (!s.isActive || s.docks == 0) return _iconRed ?? BitmapDescriptor.defaultMarker;
    if (s.bikes == 0) return _iconYellow ?? BitmapDescriptor.defaultMarker;
    if (s.bikes <= 2 || s.docks <= 2) return _iconOrange ?? BitmapDescriptor.defaultMarker;
    return _iconGreen ?? BitmapDescriptor.defaultMarker;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
              onTap: (_) {
                if (_selectedStation != null) {
                  setState(() {
                    _selectedStation = null;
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
                    const Icon(Icons.map_outlined, size: 100, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(
                      'macOS 暫時不支援原生地圖',
                      style: GoogleFonts.notoSansTc(fontSize: 18, fontWeight: FontWeight.bold),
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

          // 無 YouBike 或無鄰近站點提示訊息
          if (_statusMessage != null && !_isLoading)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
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
                        child: FloatingActionButton(
                          mini: true,
                          onPressed: _determinePosition,
                          backgroundColor: Colors.white,
                          child: const Icon(Icons.my_location, color: Colors.blue),
                        ),
                      ),
                    ),

                    // 未選取站點時顯示搜尋按鈕；已選取時顯示站點詳細卡片
                    if (_selectedStation == null)
                      Center(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (!_isSupported) return;
                            final controller = await _controller.future;
                            final center = await controller.getVisibleRegion();
                            final lat = (center.northeast.latitude + center.southwest.latitude) / 2;
                            final lng = (center.northeast.longitude + center.southwest.longitude) / 2;
                            _fetchUbikeStations(lat, lng);
                          },
                          icon: const Icon(Icons.search),
                          label: Text(
                            '🔍 搜尋此區域站點',
                            style: GoogleFonts.notoSansTc(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
                            elevation: 8,
                          ),
                        ),
                      )
                    else
                      StationDetailCard(
                        station: _selectedStation!,
                        onClose: () {
                          setState(() {
                            _selectedStation = null;
                          });
                        },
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
