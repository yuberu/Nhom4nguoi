import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/parking_lot.dart';
import 'booking_screen.dart';

class LotDetailScreen extends StatelessWidget {
  const LotDetailScreen({
    super.key,
    required this.lot,
  });

  final ParkingLot lot;

  Future<void> _book(BuildContext context) async {
    final booking = await Navigator.push<Booking>(
      context,
      MaterialPageRoute(
        builder: (_) => BookingScreen(lot: lot),
      ),
    );

    if (!context.mounted) return;

    if (booking != null) {
      Navigator.pop(context, booking);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final coordinates =
        '${lot.latitude}, ${lot.longitude}';

    return Scaffold(
      backgroundColor: cs.surface,

      // ================================
      // APP BAR
      // ================================
      appBar: AppBar(
        title: const Text('Chi tiết bãi xe'),
        centerTitle: true,
      ),

      // ================================
      // NỘI DUNG
      // ================================
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          24,
        ),
        children: [
          // ================================
          // BANNER BÃI XE
          // ================================
          Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  cs.primary,
                  cs.primaryContainer,
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -20,
                  bottom: -30,
                  child: Icon(
                    Icons.local_parking_rounded,
                    size: 180,
                    color: cs.onPrimary.withValues(
                      alpha: 0.08,
                    ),
                  ),
                ),

                Center(
                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cs.onPrimary.withValues(
                            alpha: 0.18,
                          ),
                          borderRadius:
                              BorderRadius.circular(20),
                        ),
                        child: Icon(
                          Icons.local_parking_rounded,
                          size: 52,
                          color: cs.onPrimary,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        'SMART PARKING',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(
                          color: cs.onPrimary,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ================================
          // TÊN BÃI XE
          // ================================
          Text(
            lot.name,
            style: theme.textTheme.headlineSmall
                ?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          // ĐỊA CHỈ
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                color: cs.primary,
                size: 22,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  lot.address,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // ================================
          // THÔNG TIN BÃI XE
          // ================================
          Text(
            'Thông tin bãi xe',
            style: theme.textTheme.titleLarge
                ?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius:
                  BorderRadius.circular(20),
              border: Border.all(
                color: cs.outlineVariant.withValues(
                  alpha: 0.5,
                ),
              ),
            ),
            child: Column(
              children: [
                _InfoTile(
                  icon: Icons.map_outlined,
                  label: 'Vị trí tọa độ',
                  value: coordinates,
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                  ),
                  child: Divider(
                    height: 1,
                    color: cs.outlineVariant,
                  ),
                ),

                const _InfoTile(
                  icon: Icons.bookmark_add_outlined,
                  label: 'Hình thức',
                  value: 'Đặt chỗ trực tuyến',
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ================================
          // HƯỚNG DẪN
          // ================================
          Text(
            'Hướng dẫn',
            style: theme.textTheme.titleLarge
                ?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(
                alpha: 0.45,
              ),
              borderRadius:
                  BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: cs.primary,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    'Chọn xe và thời gian gửi để đặt chỗ. '
                    'Kiểm tra thông tin trước khi xác nhận '
                    'đặt chỗ.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      // ================================
      // NÚT ĐẶT CHỖ
      // ================================
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          16,
        ),
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            top: BorderSide(
              color: cs.outlineVariant.withValues(
                alpha: 0.5,
              ),
            ),
          ),
        ),
        child: SafeArea(
          child: SizedBox(
            height: 54,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _book(context),
              icon: const Icon(
                Icons.bookmark_add_outlined,
              ),
              label: const Text(
                'Đặt chỗ ngay',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ========================================
// WIDGET HIỂN THỊ THÔNG TIN
// ========================================
class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius:
                BorderRadius.circular(14),
          ),
          child: Icon(
            icon,
            color: cs.onPrimaryContainer,
            size: 24,
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall
                    ?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                value,
                style: theme.textTheme.titleSmall
                    ?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}