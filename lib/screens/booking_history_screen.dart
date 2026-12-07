
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../models/booking.dart';
import '../services/parking_service.dart';
import '../widgets/list_state_view.dart';
import '../widgets/snack.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() =>
      _BookingHistoryScreenState();
}

class _BookingHistoryScreenState
    extends State<BookingHistoryScreen> {
  final _service = ParkingService();

  List<Booking> _bookings = [];
  final Set<int> _cancellingIds = {};

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }

    try {
      final data = await _service.getBookings();

      if (!mounted) return;

      setState(() {
        _bookings = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() => _error = e.message);

      if (_bookings.isNotEmpty) {
        showSnack(context, e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // Xác nhận và hủy đặt chỗ
  Future<void> _cancelBooking(Booking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hủy đặt chỗ?'),
        content: Text(
          'Bạn có chắc chắn muốn hủy đặt chỗ tại '
          '${booking.lotName} không?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Không'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Xác nhận hủy'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _cancellingIds.add(booking.id);
    });

    try {
      await _service.cancelBooking(booking.id);

      if (!mounted) return;

      await _load(silent: true);

      if (!mounted) return;

      showSnack(context, 'Đã hủy đặt chỗ thành công.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message);
    } finally {
      if (mounted) {
        setState(() {
          _cancellingIds.remove(booking.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử đặt chỗ'),
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: _bookings.isEmpty,
        emptyText: 'Bạn chưa có lượt đặt chỗ nào.',
        emptyIcon: Icons.history,
        onRefresh: () => _load(silent: true),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          itemCount: _bookings.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final booking = _bookings[index];
            final active = booking.status == 'active';
            final cancelling =
                _cancellingIds.contains(booking.id);

            return Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: active
                            ? cs.primaryContainer
                            : cs.surfaceContainerHighest,
                        child: Icon(
                          active
                              ? Icons.timelapse
                              : Icons.check_circle_outline,
                          color: active
                              ? cs.onPrimaryContainer
                              : cs.onSurfaceVariant,
                        ),
                      ),
                      title: Text(
                        booking.lotName.isEmpty
                            ? 'Bãi xe'
                            : booking.lotName,
                      ),
                      subtitle: Text(
                        '${booking.plate} · ${booking.hours} giờ'
                        '${booking.createdAt != null ? '\n${formatDateTime(booking.createdAt!)}' : ''}',
                      ),
                      isThreeLine: booking.createdAt != null,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatVnd(booking.totalPrice),
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            booking.statusLabel,
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),

                    if (active) ...[
                      const Divider(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: cancelling
                              ? null
                              : () => _cancelBooking(booking),
                          icon: cancelling
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cancel_outlined),
                          label: Text(
                            cancelling
                                ? 'Đang hủy...'
                                : 'Hủy đặt chỗ',
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: cs.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
