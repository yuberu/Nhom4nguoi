import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/parking_service.dart';
import '../models/parking_lot.dart';

class ParkingListScreen extends StatefulWidget {
  const ParkingListScreen({super.key});

  @override
  State<ParkingListScreen> createState() =>
      _ParkingListScreenState();
}

class _ParkingListScreenState extends State<ParkingListScreen> {
  final ParkingService _service = ParkingService();

  final TextEditingController _searchController =
      TextEditingController();

  late Future<List<ParkingLot>> _lotsFuture;

  String _keyword = '';
  Position? _currentPosition;
  bool _loadingLocation = false;

  @override
  void initState() {
    super.initState();
    _lotsFuture = _service.getLots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _lotsFuture = _service.getLots();
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Future<void> _getNearestLocation() async {
    if (_loadingLocation) return;

    setState(() {
      _loadingLocation = true;
    });

    try {
      final enabled =
          await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        _showMessage(
          'Bạn hãy bật GPS để tìm bãi xe gần nhất.',
        );
        return;
      }

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
            await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showMessage(
          'Bạn chưa cấp quyền truy cập vị trí.',
        );
        return;
      }

      if (permission ==
          LocationPermission.deniedForever) {
        _showMessage(
          'Quyền vị trí đã bị từ chối. '
          'Hãy mở cài đặt ứng dụng để cấp quyền.',
        );
        return;
      }

      final position =
          await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted) return;

      setState(() {
        _currentPosition = position;
      });

      final lots = await _lotsFuture;

      if (!mounted) return;

      if (!lots.any(_hasValidLocation)) {
        _showMessage(
          'Các bãi xe chưa có tọa độ hợp lệ. '
          'Vui lòng cập nhật dữ liệu GPS trên Supabase.',
        );
      }
    } catch (error) {
      _showMessage(
        'Không lấy được vị trí: $error',
      );
    } finally {
      if (mounted) {
        setState(() {
          _loadingLocation = false;
        });
      }
    }
  }

  bool _hasValidLocation(ParkingLot parking) {
    final lat = parking.latitude;
    final lng = parking.longitude;

    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180 &&
        !(lat == 0 && lng == 0);
  }

  double? _distance(ParkingLot parking) {
    final position = _currentPosition;

    if (position == null ||
        !_hasValidLocation(parking)) {
      return null;
    }

    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      parking.latitude,
      parking.longitude,
    );
  }

  List<ParkingLot> _filterLots(
    List<ParkingLot> lots,
  ) {
    final keyword = _keyword.trim().toLowerCase();

    final result = lots.where((parking) {
      return parking.name
              .toLowerCase()
              .contains(keyword) ||
          parking.address
              .toLowerCase()
              .contains(keyword);
    }).toList();

    if (_currentPosition != null) {
      result.sort((a, b) {
        final distanceA = _distance(a);
        final distanceB = _distance(b);

        if (distanceA == null &&
            distanceB == null) {
          return 0;
        }

        if (distanceA == null) return 1;
        if (distanceB == null) return -1;

        return distanceA.compareTo(distanceB);
      });
    }

    return result;
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    }

    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh sách bãi xe'),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới',
          ),
        ],
      ),
      body: FutureBuilder<List<ParkingLot>>(
        future: _lotsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Lỗi: ${snapshot.error}'),
                  ElevatedButton(
                    onPressed: _reload,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }

          final lots = snapshot.data ?? [];
          final filteredLots = _filterLots(lots);

          return Column(
            children: [
              // THANH TÌM KIẾM
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _keyword = value;
                    });
                  },
                  decoration: InputDecoration(
                    hintText:
                        'Tìm tên hoặc địa chỉ bãi xe...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _keyword.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();

                              setState(() {
                                _keyword = '';
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              // NÚT GẦN NHẤT
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _loadingLocation
                        ? null
                        : _getNearestLocation,
                    icon: _loadingLocation
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(
                            Icons.near_me,
                          ),
                    label: Text(
                      _loadingLocation
                          ? 'Đang lấy vị trí...'
                          : _currentPosition != null
                              ? 'Đã sắp xếp theo gần nhất'
                              : 'Gần nhất',
                    ),
                  ),
                ),
              ),

              // SỐ LƯỢNG KẾT QUẢ
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Tìm thấy ${filteredLots.length}'
                    '/${lots.length} bãi xe',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              // DANH SÁCH BÃI XE
              Expanded(
                child: filteredLots.isEmpty
                    ? const Center(
                        child: Text(
                          'Không tìm thấy bãi xe phù hợp.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: filteredLots.length,
                        itemBuilder: (context, index) {
                          final parking =
                              filteredLots[index];

                          final distance =
                              _distance(parking);

                          return Card(
                            margin:
                                const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: ListTile(
                              leading: const Icon(
                                Icons.local_parking,
                                color: Colors.blue,
                              ),
                              title: Text(parking.name),
                              subtitle: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                children: [
                                  Text(parking.address),
                                  if (distance != null)
                                    Padding(
                                      padding:
                                          const EdgeInsets
                                              .only(top: 4),
                                      child: Text(
                                        'Cách bạn '
                                        '${_formatDistance(distance)}',
                                        style:
                                            const TextStyle(
                                          color:
                                              Colors.green,
                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              trailing: const Icon(
                                Icons.arrow_forward_ios,
                              ),
                              onTap: () {
                                Navigator.pop(
                                  context,
                                  parking.name,
                                );
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}