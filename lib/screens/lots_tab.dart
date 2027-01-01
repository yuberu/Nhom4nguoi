import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../core/api_client.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../services/parking_service.dart';
import '../widgets/list_state_view.dart';
import '../widgets/snack.dart';
import 'lot_detail_screen.dart';

class LotsTab extends StatefulWidget {
  const LotsTab({super.key});

  @override
  State<LotsTab> createState() => _LotsTabState();
}

class _LotsTabState extends State<LotsTab> {
  final ParkingService _service = ParkingService();

  final TextEditingController _searchController =
      TextEditingController();

  List<ParkingLot> _lots = [];

  bool _loading = true;
  bool _requestInProgress = false;
  bool _locationLoading = false;

  String? _error;
  String? _locationMessage;
  String _keyword = '';

  double? _currentLatitude;
  double? _currentLongitude;

  @override
  void initState() {
    super.initState();
    _load();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_requestInProgress) return;

    _requestInProgress = true;

    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final data = await _service.getLots();

      if (!mounted) return;

      setState(() {
        _lots = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message;
      });

      if (_lots.isNotEmpty) {
        showSnack(context, e.message);
      }
    } catch (_) {
      if (!mounted) return;

      const message = 'Không thể tải danh sách bãi xe.';

      setState(() {
        _error = message;
      });

      if (_lots.isNotEmpty) {
        showSnack(context, message);
      }
    } finally {
      _requestInProgress = false;

      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    if (_locationLoading) return;

    setState(() {
      _locationLoading = true;
      _locationMessage = null;
    });

    try {
      final enabled =
          await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        if (!mounted) return;

        setState(() {
          _locationMessage =
              'Vui lòng bật GPS để tìm bãi xe gần nhất.';
        });

        return;
      }

      var permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission =
            await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;

        setState(() {
          _locationMessage =
              'Bạn chưa cấp quyền truy cập vị trí.';
        });

        return;
      }

      if (permission ==
          LocationPermission.deniedForever) {
        if (!mounted) return;

        setState(() {
          _locationMessage =
              'Quyền vị trí đang bị chặn trong cài đặt.';
        });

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
        _currentLatitude = position.latitude;
        _currentLongitude = position.longitude;
        _locationMessage = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _locationMessage =
            'Không thể lấy vị trí hiện tại.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _locationLoading = false;
        });
      }
    }
  }

  // Kiểm tra tọa độ bãi xe hợp lệ.
  bool _hasValidCoordinates(ParkingLot lot) {
    return lot.latitude.isFinite &&
        lot.longitude.isFinite &&
        lot.latitude >= -90 &&
        lot.latitude <= 90 &&
        lot.longitude >= -180 &&
        lot.longitude <= 180 &&
        !(lot.latitude == 0 && lot.longitude == 0);
  }

  // Tính khoảng cách đường chim bay (km).
  double? _distanceTo(ParkingLot lot) {
    final currentLat = _currentLatitude;
    final currentLon = _currentLongitude;

    if (currentLat == null || currentLon == null) {
      return null;
    }

    if (!_hasValidCoordinates(lot)) {
      return null;
    }

    const earthRadius = 6371.0;

    double radians(double degree) {
      return degree * math.pi / 180;
    }

    final dLat = radians(lot.latitude - currentLat);
    final dLon = radians(lot.longitude - currentLon);

    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(radians(currentLat)) *
            math.cos(radians(lot.latitude)) *
            math.pow(math.sin(dLon / 2), 2);

    final value = a.toDouble().clamp(0.0, 1.0);

    return earthRadius *
        2 *
        math.atan2(
          math.sqrt(value),
          math.sqrt(1 - value),
        );
  }

  // Tìm bãi gần nhất trong toàn bộ danh sách.
  ParkingLot? get _nearestLot {
    ParkingLot? nearest;
    double? nearestDistance;

    for (final lot in _lots) {
      final distance = _distanceTo(lot);

      if (distance == null) continue;

      if (nearestDistance == null ||
          distance < nearestDistance) {
        nearest = lot;
        nearestDistance = distance;
      }
    }

    return nearest;
  }

  // Nội dung tự động hiển thị trên đầu màn hình.
  String get _nearestMessage {
    if (_locationLoading) {
      return 'Đang tìm bãi xe gần nhất...';
    }

    if (_locationMessage != null) {
      return _locationMessage!;
    }

    if (_currentLatitude == null) {
      return 'Đang xác định vị trí...';
    }

    if (_loading) {
      return 'Đang tải danh sách bãi xe...';
    }

    if (_error != null && _lots.isEmpty) {
      return 'Không thể tải thông tin bãi xe.';
    }

    final nearest = _nearestLot;

    if (nearest == null) {
      return 'Chưa tìm được bãi xe có tọa độ hợp lệ.';
    }

    return 'Gần nhất: ${nearest.name} '
        '(${_distanceLabel(nearest)})';
  }

  // Tìm kiếm và sắp xếp bãi xe gần đến xa.
  List<ParkingLot> get _filteredLots {
    final keyword = _keyword.trim().toLowerCase();

    final result = _lots.where((lot) {
      return keyword.isEmpty ||
          lot.name.toLowerCase().contains(keyword) ||
          lot.address.toLowerCase().contains(keyword);
    }).toList();

    result.sort((a, b) {
      final distanceA = _distanceTo(a);
      final distanceB = _distanceTo(b);

      if (distanceA == null && distanceB == null) {
        return a.id.compareTo(b.id);
      }

      if (distanceA == null) return 1;
      if (distanceB == null) return -1;

      return distanceA.compareTo(distanceB);
    });

    return result;
  }

  String? _distanceLabel(ParkingLot lot) {
    final distance = _distanceTo(lot);

    if (distance == null) return null;

    if (distance < 1) {
      return '${(distance * 1000).round()} m';
    }

    return '${distance.toStringAsFixed(1)} km';
  }

  Future<void> _openDetail(ParkingLot lot) async {
    final Booking? booking =
        await Navigator.push<Booking>(
      context,
      MaterialPageRoute(
        builder: (_) => LotDetailScreen(lot: lot),
      ),
    );

    if (!mounted) return;

    if (booking != null) {
      showSnack(
        context,
        'Đặt chỗ tại ${lot.name} thành công!',
      );
    }

    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filteredLots = _filteredLots;
    final nearestLot = _nearestLot;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: SafeArea(
        child: Column(
          children: [
            // THANH TÌM KIẾM
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                14,
                16,
                12,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.04,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _keyword = value;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Tìm theo tên hoặc địa chỉ...',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF5964A8),
                    ),
                    suffixIcon: _keyword.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();

                              setState(() {
                                _keyword = '';
                              });
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding:
                        const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                  ),
                ),
              ),
            ),

            // TỰ ĐỘNG HIỂN THỊ BÃI XE GẦN NHẤT
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.near_me_outlined,
                    size: 17,
                    color: Color(0xFF5964A8),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _nearestMessage,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _locationLoading
                        ? null
                        : _getCurrentLocation,
                    child: Text(
                      _currentLatitude == null
                          ? 'Bật vị trí'
                          : 'Cập nhật',
                      style: const TextStyle(
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // TIÊU ĐỀ DANH SÁCH
            Padding(
              padding: const EdgeInsets.fromLTRB(
                18,
                4,
                18,
                12,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Danh sách bãi xe',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF20243A),
                      ),
                    ),
                  ),
                  Text(
                    '${filteredLots.length} bãi xe',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _loading
                        ? null
                        : () => _load(),
                    tooltip: 'Làm mới',
                    icon: const Icon(Icons.refresh),
                    color: colors.primary,
                  ),
                ],
              ),
            ),

            // DANH SÁCH BÃI XE
            Expanded(
              child: ListStateView(
                loading: _loading,
                error: _error,
                isEmpty: _lots.isEmpty,
                emptyText: 'Chưa có bãi xe nào.',
                emptyIcon: Icons.local_parking_outlined,
                onRefresh: () => _load(),
                child: filteredLots.isEmpty
                    ? ListView(
                        physics:
                            const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 100),
                          Center(
                            child: Text(
                              'Không tìm thấy bãi xe phù hợp.',
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        physics:
                            const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        itemCount: filteredLots.length,
                        itemBuilder: (context, index) {
                          final lot = filteredLots[index];

                          return _LotCard(
                            lot: lot,
                            distanceLabel: _distanceLabel(lot),
                            isNearest: lot.id == nearestLot?.id,
                            onTap: () => _openDetail(lot),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LotCard extends StatelessWidget {
  const _LotCard({
    required this.lot,
    required this.distanceLabel,
    required this.isNearest,
    required this.onTap,
  });

  final ParkingLot lot;
  final String? distanceLabel;
  final bool isNearest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasSpace = lot.availableSpaces > 0;

    final spaceColor = hasSpace
        ? const Color(0xFF21845C)
        : const Color(0xFFE05252);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              _LotImage(imageUrl: lot.imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isNearest)
                      Container(
                        margin: const EdgeInsets.only(
                          bottom: 5,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDF0FF),
                          borderRadius:
                              BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Gần nhất',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF5964A8),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    Text(
                      lot.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF25283A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      lot.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (lot.hourlyPrice > 0)
                      Text(
                        '${_formatPrice(lot.hourlyPrice)} đ/giờ',
                        style: const TextStyle(
                          color: Color(0xFF21845C),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.local_parking,
                          size: 15,
                          color: spaceColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            hasSpace
                                ? '${lot.availableSpaces}/${lot.capacity} chỗ trống'
                                : 'Hết chỗ',
                            style: TextStyle(
                              fontSize: 12,
                              color: spaceColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (distanceLabel != null) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: Color(0xFF5964A8),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Cách $distanceLabel',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right,
                color: Colors.grey.shade500,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatPrice(double price) {
  final digits = price.round().toString();

  return digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
}

class _LotImage extends StatelessWidget {
  const _LotImage({
    required this.imageUrl,
  });

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(imageUrl.trim());

    final valid = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 72,
        height: 72,
        child: valid
            ? Image.network(
                imageUrl.trim(),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const _LotImagePlaceholder(),
              )
            : const _LotImagePlaceholder(),
      ),
    );
  }
}

class _LotImagePlaceholder extends StatelessWidget {
  const _LotImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFEEF0FF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.local_parking,
        color: Color(0xFF4B559D),
        size: 30,
      ),
    );
  }
}