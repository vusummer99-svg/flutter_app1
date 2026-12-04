import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

enum ActivePointTarget {
  start, // Đang chọn Điểm xuất phát
  dest,  // Đang chọn Điểm đích
}

class MapDeliveryScreen extends StatefulWidget {
  const MapDeliveryScreen({super.key});

  @override
  State<MapDeliveryScreen> createState() => _MapDeliveryScreenState();
}

class _MapDeliveryScreenState extends State<MapDeliveryScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _startAddressController = TextEditingController();
  final TextEditingController _destAddressController = TextEditingController();

  ActivePointTarget _activeTarget = ActivePointTarget.start;
  bool _isLoading = false;

  // Tọa độ và địa chỉ mặc định ban đầu
  LatLng? _startPoint = const LatLng(10.8068, 106.6295);
  LatLng? _destPoint = const LatLng(10.7928, 106.6669);

  List<LatLng> _polylinePoints = [];
  String _distanceText = "-- km";
  String _durationText = "-- phút";

  @override
  void initState() {
    super.initState();
    _startAddressController.text = "236 Lê Trọng Tấn, P. Tây Thạnh, Q. Tân Phú";
    _destAddressController.text = "236B Lê Văn Sỹ, P. 1, Q. Tân Bình";
    _calculateRoadRoute(_startPoint!, _destPoint!);
  }

  @override
  void dispose() {
    _startAddressController.dispose();
    _destAddressController.dispose();
    super.dispose();
  }

  // Đặt lại bản đồ
  void _resetMap() {
    setState(() {
      _startPoint = const LatLng(10.8068, 106.6295);
      _destPoint = const LatLng(10.7928, 106.6669);
      _startAddressController.text = "236 Lê Trọng Tấn, P. Tây Thạnh, Q. Tân Phú";
      _destAddressController.text = "236B Lê Văn Sỹ, P. 1, Q. Tân Bình";
      _activeTarget = ActivePointTarget.start;
    });
    _calculateRoadRoute(_startPoint!, _destPoint!);
  }

  // Tìm kiếm địa chỉ từ ô nhập
  Future<void> _searchAddress(String query, {required bool isStart}) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    LatLng? foundPoint;
    String resolvedName = cleanQuery;

    // 1. Kiểm tra một số từ khóa địa danh phổ biến
    final lowerQ = cleanQuery.toLowerCase();
    if (lowerQ.contains('lê trọng tấn') || lowerQ.contains('tây thạnh')) {
      foundPoint = const LatLng(10.8068, 106.6295);
      resolvedName = "236 Lê Trọng Tấn, P. Tây Thạnh, Q. Tân Phú";
    } else if (lowerQ.contains('lê văn sỹ') || lowerQ.contains('hcmunre')) {
      foundPoint = const LatLng(10.7928, 106.6669);
      resolvedName = "236B Lê Văn Sỹ, P. 1, Q. Tân Bình";
    } else if (lowerQ.contains('sân bay') || lowerQ.contains('tân sơn nhất')) {
      foundPoint = const LatLng(10.8184, 106.6588);
      resolvedName = "Sân bay Quốc tế Tân Sơn Nhất, Q. Tân Bình";
    } else if (lowerQ.contains('cộng hòa') || lowerQ.contains('etown')) {
      foundPoint = const LatLng(10.8015, 106.6535);
      resolvedName = "Đại lộ Cộng Hòa (Etown), Q. Tân Bình";
    } else if (lowerQ.contains('thống nhất') || lowerQ.contains('bảy hiền')) {
      foundPoint = const LatLng(10.7915, 106.6534);
      resolvedName = "Bệnh viện Thống Nhất - Ngã tư Bảy Hiền, Q. Tân Bình";
    } else if (lowerQ.contains('bến thành')) {
      foundPoint = const LatLng(10.7725, 106.6980);
      resolvedName = "Chợ Bến Thành, Quận 1, TP.HCM";
    }

    // 2. Tra cứu trực tuyến qua OpenStreetMap Nominatim
    if (foundPoint == null) {
      try {
        final searchUrl =
            'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent('$cleanQuery, TP.HCM, Việt Nam')}&format=json&limit=3&countrycodes=vn';
        final res = await http
            .get(Uri.parse(searchUrl), headers: {'User-Agent': 'HealthCareApp/1.0'})
            .timeout(const Duration(seconds: 4));

        if (res.statusCode == 200) {
          final list = json.decode(utf8.decode(res.bodyBytes)) as List;
          if (list.isNotEmpty) {
            final first = list.first;
            final lat = double.tryParse(first['lat']?.toString() ?? '');
            final lon = double.tryParse(first['lon']?.toString() ?? '');
            if (lat != null && lon != null) {
              foundPoint = LatLng(lat, lon);
              final rawName = (first['display_name'] ?? cleanQuery) as String;
              final parts = rawName.split(',');
              resolvedName = parts.length > 3 ? parts.take(3).join(',').trim() : rawName;
            }
          }
        }
      } catch (_) {}
    }

    // 3. Tra cứu mở rộng nếu cần
    if (foundPoint == null) {
      try {
        final searchUrl2 =
            'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(cleanQuery)}&format=json&limit=3&countrycodes=vn';
        final res2 = await http
            .get(Uri.parse(searchUrl2), headers: {'User-Agent': 'HealthCareApp/1.0'})
            .timeout(const Duration(seconds: 4));

        if (res2.statusCode == 200) {
          final list = json.decode(utf8.decode(res2.bodyBytes)) as List;
          if (list.isNotEmpty) {
            final first = list.first;
            final lat = double.tryParse(first['lat']?.toString() ?? '');
            final lon = double.tryParse(first['lon']?.toString() ?? '');
            if (lat != null && lon != null) {
              foundPoint = LatLng(lat, lon);
              final rawName = (first['display_name'] ?? cleanQuery) as String;
              final parts = rawName.split(',');
              resolvedName = parts.length > 3 ? parts.take(3).join(',').trim() : rawName;
            }
          }
        }
      } catch (_) {}
    }

    setState(() => _isLoading = false);

    if (foundPoint != null) {
      if (isStart) {
        _startPoint = foundPoint;
        _startAddressController.text = resolvedName;
      } else {
        _destPoint = foundPoint;
        _destAddressController.text = resolvedName;
      }
      setState(() {});

      if (_startPoint != null && _destPoint != null) {
        await _calculateRoadRoute(_startPoint!, _destPoint!);
      } else {
        _mapController.move(foundPoint, 15.5);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✓ Đã tìm thấy: $resolvedName"),
            backgroundColor: const Color(0xFF0284C7),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Không tìm thấy địa chỉ '$cleanQuery'. Bạn có thể chạm trực tiếp trên bản đồ để chọn vị trí."),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // Xử lý khi người dùng chạm vào bản đồ
  Future<void> _handleMapTap(LatLng point) async {
    setState(() => _isLoading = true);

    if (_activeTarget == ActivePointTarget.start) {
      // Đang chọn Điểm xuất phát
      _startPoint = point;
      _startAddressController.text = "Đang tra cứu địa chỉ...";
      setState(() {});

      final address = await _reverseGeocode(point);
      _startAddressController.text = address;
      setState(() {});

      // Tự động chuyển tiêu điểm sang Điểm đích nếu chưa có
      if (_destPoint == null) {
        _activeTarget = ActivePointTarget.dest;
      }
    } else {
      // Đang chọn Điểm đích
      _destPoint = point;
      _destAddressController.text = "Đang tra cứu địa chỉ...";
      setState(() {});

      final address = await _reverseGeocode(point);
      _destAddressController.text = address;
      setState(() {});
    }

    if (_startPoint != null && _destPoint != null) {
      await _calculateRoadRoute(_startPoint!, _destPoint!);
    } else {
      _mapController.move(point, 15.0);
    }

    setState(() => _isLoading = false);
  }

  // Tra cứu địa chỉ thực tế từ tọa độ (Reverse Geocoding)
  Future<String> _reverseGeocode(LatLng point) async {
    try {
      final url = 'https://nominatim.openstreetmap.org/reverse?lat=${point.latitude}&lon=${point.longitude}&format=json';
      final res = await http
          .get(Uri.parse(url), headers: {'User-Agent': 'HealthCareApp/1.0'})
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        final displayName = (data['display_name'] ?? '') as String;
        if (displayName.isNotEmpty) {
          final parts = displayName.split(',');
          if (parts.length > 3) {
            return parts.take(3).join(',').trim();
          }
          return displayName;
        }
      }
    } catch (_) {}
    return "Vị trí (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})";
  }

  // Tính toán lộ trình đường bộ thực tế qua OSRM
  Future<void> _calculateRoadRoute(LatLng start, LatLng dest) async {
    try {
      final url =
          'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${dest.longitude},${dest.latitude}?overview=full&geometries=geojson';
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data['code'] == 'Ok' && data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final coords = route['geometry']['coordinates'] as List;
          final distanceMeters = (route['distance'] as num).toDouble();
          final durationSeconds = (route['duration'] as num).toDouble();

          final poly = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();

          setState(() {
            _polylinePoints = poly;
            _distanceText = "${(distanceMeters / 1000).toStringAsFixed(1)} km";
            final mins = (durationSeconds / 60).round();
            _durationText = mins > 0 ? "$mins phút" : "< 1 phút";
          });

          _fitRoute();
          return;
        }
      }
    } catch (_) {}

    _fallbackDirectRoute(start, dest);
  }

  void _fallbackDirectRoute(LatLng start, LatLng dest) {
    const double earthRadiusKm = 6371.0;
    final dLat = (dest.latitude - start.latitude) * pi / 180.0;
    final dLon = (dest.longitude - start.longitude) * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(start.latitude * pi / 180.0) * cos(dest.latitude * pi / 180.0) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    final distance = earthRadiusKm * c;

    setState(() {
      _polylinePoints = [start, dest];
      _distanceText = "${distance.toStringAsFixed(1)} km";
      _durationText = "${(distance * 3).round()} phút";
    });
    _fitRoute();
  }

  void _fitRoute() {
    if (_polylinePoints.length >= 2) {
      final bounds = LatLngBounds.fromPoints(_polylinePoints);
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(50)),
      );
    } else if (_startPoint != null) {
      _mapController.move(_startPoint!, 15.0);
    }
  }

  void _zoomIn() {
    final curZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, curZoom + 1.0);
  }

  void _zoomOut() {
    final curZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, curZoom - 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bản Đồ Dẫn Đường & Định Vị', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: const Color(0xFF0284C7),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Đặt lại tuyến đường',
            onPressed: _resetMap,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isLoading) const LinearProgressIndicator(color: Colors.orange),

          // Upper Panel: Chọn chế độ gán (Điểm xuất phát / Điểm đích) & Ô nhập tìm kiếm
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 4, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Thanh chọn gán Điểm xuất phát / Điểm đích
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        avatar: Icon(
                          Icons.trip_origin,
                          size: 16,
                          color: _activeTarget == ActivePointTarget.start ? const Color(0xFF0284C7) : Colors.grey,
                        ),
                        label: const Text('Điểm xuất phát', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        selected: _activeTarget == ActivePointTarget.start,
                        selectedColor: const Color(0xFFE0F2FE),
                        onSelected: (_) => setState(() => _activeTarget = ActivePointTarget.start),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        avatar: Icon(
                          Icons.location_on,
                          size: 16,
                          color: _activeTarget == ActivePointTarget.dest ? const Color(0xFFDC2626) : Colors.grey,
                        ),
                        label: const Text('Điểm đích', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        selected: _activeTarget == ActivePointTarget.dest,
                        selectedColor: const Color(0xFFFEE2E2),
                        onSelected: (_) => setState(() => _activeTarget = ActivePointTarget.dest),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Ô NHẬP TÌM KIẾM ĐỊA CHỈ: ĐIỂM XUẤT PHÁT
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _activeTarget = ActivePointTarget.start),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: _activeTarget == ActivePointTarget.start ? const Color(0xFF0284C7) : const Color(0xFFE0F2FE),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.trip_origin,
                          color: _activeTarget == ActivePointTarget.start ? Colors.white : const Color(0xFF0284C7),
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Điểm xuất phát:",
                            style: TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _activeTarget == ActivePointTarget.start ? const Color(0xFF0284C7) : const Color(0xFFCBD5E1),
                                width: _activeTarget == ActivePointTarget.start ? 1.5 : 1.0,
                              ),
                            ),
                            child: TextField(
                              controller: _startAddressController,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                              onTap: () => setState(() => _activeTarget = ActivePointTarget.start),
                              decoration: InputDecoration(
                                hintText: "Nhập địa chỉ xuất phát hoặc chạm bản đồ...",
                                hintStyle: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.normal),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                border: InputBorder.none,
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_startAddressController.text.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(Icons.clear, size: 16, color: Colors.grey),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        onPressed: () {
                                          _startAddressController.clear();
                                          setState(() {});
                                        },
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.search, size: 18, color: Color(0xFF0284C7)),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                      tooltip: "Tìm kiếm điểm xuất phát",
                                      onPressed: () => _searchAddress(_startAddressController.text, isStart: true),
                                    ),
                                  ],
                                ),
                              ),
                              onSubmitted: (val) => _searchAddress(val, isStart: true),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 11.0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(height: 6, child: VerticalDivider(thickness: 1.5, color: Colors.grey)),
                  ),
                ),

                // Ô NHẬP TÌM KIẾM ĐỊA CHỈ: ĐIỂM ĐÍCH
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _activeTarget = ActivePointTarget.dest),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: _activeTarget == ActivePointTarget.dest ? const Color(0xFFDC2626) : const Color(0xFFFEE2E2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.location_on,
                          color: _activeTarget == ActivePointTarget.dest ? Colors.white : const Color(0xFFDC2626),
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Điểm đích:",
                            style: TextStyle(fontSize: 10.5, color: Colors.grey, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _activeTarget == ActivePointTarget.dest ? const Color(0xFFDC2626) : const Color(0xFFCBD5E1),
                                width: _activeTarget == ActivePointTarget.dest ? 1.5 : 1.0,
                              ),
                            ),
                            child: TextField(
                              controller: _destAddressController,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                              onTap: () => setState(() => _activeTarget = ActivePointTarget.dest),
                              decoration: InputDecoration(
                                hintText: "Nhập địa chỉ đích đến...",
                                hintStyle: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.normal),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                border: InputBorder.none,
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_destAddressController.text.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(Icons.clear, size: 16, color: Colors.grey),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        onPressed: () {
                                          _destAddressController.clear();
                                          setState(() {});
                                        },
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.search, size: 18, color: Color(0xFFDC2626)),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                      tooltip: "Tìm kiếm điểm đích",
                                      onPressed: () => _searchAddress(_destAddressController.text, isStart: false),
                                    ),
                                  ],
                                ),
                              ),
                              onSubmitted: (val) => _searchAddress(val, isStart: false),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Metrics: Khoảng cách & Thời gian di chuyển (Chống tràn tuyệt đối)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.straighten, size: 16, color: Color(0xFF0284C7)),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Khoảng cách", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                Text(_distanceText, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0284C7))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 28, color: Colors.grey.shade300),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.schedule, size: 16, color: Color(0xFFEA580C)),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Thời gian ước tính", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                Text(_durationText, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFEA580C))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bản đồ OpenStreetMap tương tác
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _startPoint ?? const LatLng(10.8068, 106.6295),
                    initialZoom: 13.5,
                    minZoom: 10.0,
                    maxZoom: 18.0,
                    onTap: (tapPosition, point) => _handleMapTap(point),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.healthcare.app',
                      maxNativeZoom: 19,
                    ),

                    // Lớp vẽ đường đi Polyline
                    if (_polylinePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _polylinePoints,
                            color: const Color(0xFF0284C7),
                            strokeWidth: 5.5,
                            borderStrokeWidth: 2.0,
                            borderColor: const Color(0xFF0369A1),
                          ),
                        ],
                      ),

                    // Lớp Markers Điểm xuất phát & Điểm đích
                    MarkerLayer(
                      markers: [
                        // Marker Điểm xuất phát
                        if (_startPoint != null)
                          Marker(
                            point: _startPoint!,
                            width: 130,
                            height: 65,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7),
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)],
                                  ),
                                  child: const Text(
                                    'Điểm xuất phát',
                                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const Icon(Icons.location_on, color: Color(0xFF0284C7), size: 30),
                              ],
                            ),
                          ),

                        // Marker Điểm đích
                        if (_destPoint != null)
                          Marker(
                            point: _destPoint!,
                            width: 130,
                            height: 65,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDC2626),
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)],
                                  ),
                                  child: const Text(
                                    'Điểm đích',
                                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 32),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),

                // Tooltip chỉ dẫn tương tác góc trên bên trái
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _activeTarget == ActivePointTarget.start ? Icons.trip_origin : Icons.location_on,
                          size: 14,
                          color: _activeTarget == ActivePointTarget.start ? const Color(0xFF0284C7) : const Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _activeTarget == ActivePointTarget.start
                              ? 'Đang chọn: Điểm xuất phát (Chạm bản đồ)'
                              : 'Đang chọn: Điểm đích (Chạm bản đồ)',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                  ),
                ),

                // Nút điều khiển bản đồ góc trên bên phải
                Positioned(
                  top: 12,
                  right: 12,
                  child: Column(
                    children: [
                      _mapBtn(Icons.center_focus_strong, 'Vừa khung tuyến đường', _fitRoute),
                      const SizedBox(height: 8),
                      _mapBtn(Icons.add, 'Phóng to', _zoomIn),
                      const SizedBox(height: 8),
                      _mapBtn(Icons.remove, 'Thu nhỏ', _zoomOut),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapBtn(IconData icon, String tooltip, VoidCallback onTap) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: IconButton(
        icon: Icon(icon, color: const Color(0xFF1E293B), size: 20),
        tooltip: tooltip,
        onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
