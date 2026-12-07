
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../services/parking_service.dart';
import '../widgets/list_state_view.dart';
import '../widgets/snack.dart';
import 'lot_detail_screen.dart';

/// Tab 1: Danh sách bãi xe lấy từ Backend API.
class LotsTab extends StatefulWidget {
  const LotsTab({super.key});

  @override
  State<LotsTab> createState() => _LotsTabState();
}

class _LotsTabState extends State<LotsTab> {
  final ParkingService _service = ParkingService();

  List<ParkingLot> _lots = [];

  bool _loading = true;
  bool _requestInProgress = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Tải danh sách bãi xe từ API.
  Future<void> _load({bool silent = false}) async {
    // Tránh gửi nhiều request cùng lúc.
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
        showSnack(
          context,
          'Không thể tải danh sách bãi xe.',
        );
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

  /// Mở màn hình chi tiết bãi xe.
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

      // Tải lại dữ liệu sau khi đặt chỗ thành công.
      await _load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bãi giữ xe'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _loading ? null : () => _load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: _lots.isEmpty,
        emptyText: 'Chưa có bãi xe nào.',
        emptyIcon: Icons.local_parking_outlined,
        onRefresh: () => _load(),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          itemCount: _lots.length,
          itemBuilder: (context, index) {
            final lot = _lots[index];

            return _LotCard(
              lot: lot,
              onTap: () => _openDetail(lot),
            );
          },
        ),
      ),
    );
  }
}

/// Thẻ hiển thị thông tin một bãi xe.
class _LotCard extends StatelessWidget {
  const _LotCard({
    required this.lot,
    required this.onTap,
  });

  final ParkingLot lot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final latitude = lot.latitude;
    final longitude = lot.longitude;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Biểu tượng bãi xe.
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.local_parking,
                  size: 34,
                  color: colors.onPrimaryContainer,
                ),
              ),

              const SizedBox(width: 14),

              // Thông tin bãi xe.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lot.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Địa chỉ.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 17,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            lot.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    // Tọa độ.
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '$latitude, $longitude',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Icon(
                Icons.chevron_right,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
