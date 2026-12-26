
import 'package:flutter/material.dart';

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
  String? _error;
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _load();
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

      setState(() {
        _error = 'Không thể tải danh sách bãi xe.';
      });

      if (_lots.isNotEmpty) {
        showSnack(context, 'Không thể tải danh sách bãi xe.');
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

  List<ParkingLot> get _filteredLots {
    final keyword = _keyword.trim().toLowerCase();

    if (keyword.isEmpty) return _lots;

    return _lots.where((lot) {
      return lot.name.toLowerCase().contains(keyword) ||
          lot.address.toLowerCase().contains(keyword);
    }).toList();
  }

  Future<void> _openDetail(ParkingLot lot) async {
    final Booking? booking = await Navigator.push<Booking>(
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

      await _load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: SafeArea(
        child: Column(
          children: [
            // Thanh tìm kiếm
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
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
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                  ),
                ),
              ),
            ),

            // Tiêu đề danh sách
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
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
                    '${_filteredLots.length} bãi xe',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _loading ? null : () => _load(),
                    tooltip: 'Làm mới',
                    icon: const Icon(Icons.refresh),
                    color: colors.primary,
                  ),
                ],
              ),
            ),

            // Danh sách bãi xe
            Expanded(
              child: ListStateView(
                loading: _loading,
                error: _error,
                isEmpty: _lots.isEmpty,
                emptyText: 'Chưa có bãi xe nào.',
                emptyIcon: Icons.local_parking_outlined,
                onRefresh: () => _load(),
                child: _filteredLots.isEmpty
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
                          16, 0, 16, 16,
                        ),
                        itemCount: _filteredLots.length,
                        itemBuilder: (context, index) {
                          final lot = _filteredLots[index];

                          return _LotCard(
                            lot: lot,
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
    required this.onTap,
  });

  final ParkingLot lot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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

              // Thông tin bãi xe
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_formatPrice(lot.hourlyPrice)} đ/giờ',
                            style: const TextStyle(
                              color: Color(0xFF21845C),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.directions_car_outlined,
                          size: 15,
                          color: Color(0xFF5964A8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${lot.capacity} chỗ',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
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
  const _LotImage({required this.imageUrl});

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
                errorBuilder: (_, _, _) => const _LotImagePlaceholder(),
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
