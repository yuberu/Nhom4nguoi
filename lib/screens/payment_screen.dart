
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/api_client.dart';
import '../models/booking.dart';
import '../services/parking_service.dart';

class PaymentScreen extends StatefulWidget {
PaymentScreen({
  super.key,
  Booking? booking,
  List<Booking>? bookings,
})  : assert(
        booking != null ||
            (bookings != null && bookings.isNotEmpty),
      ),
      bookings = bookings ??
          (booking != null
              ? <Booking>[booking]
              : const <Booking>[]);

  final List<Booking> bookings;

  @override
  State<PaymentScreen> createState() =>
      _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final ParkingService _service = ParkingService();

  bool _loading = false;
  bool _paid = false;

  List<int> get _bookingIds =>
      widget.bookings.map((e) => e.id).toList();

  num get _totalPrice {
    return widget.bookings.fold<num>(
      0,
      (total, booking) => total + booking.totalPrice,
    );
  }

  bool get _isMultiple =>
      widget.bookings.length > 1;

  String get _bookingCode {
    return _bookingIds.map((id) => '#$id').join(', ');
  }

  @override
  void initState() {
    super.initState();

    _paid = widget.bookings.every(
      (booking) =>
          booking.paymentStatus.toLowerCase() ==
          'da_thanh_toan',
    );
  }

  // =========================================
  // XÁC NHẬN THANH TOÁN
  // =========================================

  Future<void> _confirmPayment() async {
    if (_loading || _paid) return;

    if (_bookingIds.isEmpty ||
        _bookingIds.any((id) => id <= 0)) {
      _showMessage('Mã đặt chỗ không hợp lệ.');
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      if (_isMultiple) {
        await _service.confirmMultiplePayments(
          _bookingIds,
        );
      } else {
        await _service.confirmPayment(
          _bookingIds.first,
        );
      }

      if (!mounted) return;

      setState(() {
        _paid = true;
      });
    } on ApiException catch (e) {
      if (mounted) {
        _showMessage(e.message);
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Không thể xác nhận thanh toán.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // =========================================
  // ĐỊNH DẠNG TIỀN
  // =========================================

  String _formatPrice(num value) {
    return value.round().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  // =========================================
  // GIAO DIỆN
  // =========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thanh toán'),
        centerTitle: true,
        automaticallyImplyLeading: !_paid,
      ),
      body: SafeArea(
        child: _paid
            ? _buildSuccess(theme)
            : _buildPayment(theme),
      ),
      bottomNavigationBar: _paid
          ? _buildFinishButton()
          : null,
    );
  }

  Widget _buildPayment(ThemeData theme) {
    final cs = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: 52,
            color: cs.primary,
          ),

          const SizedBox(height: 16),

          Text(
            'Thanh toán QR',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _isMultiple
                ? 'Thanh toán cho ${widget.bookings.length} đơn đặt chỗ.'
                : 'Quét mã QR và xác nhận thanh toán.',
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 24),

          // =================================
          // THÔNG TIN ĐƠN HÀNG
          // =================================

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _infoRow(
                  'Số đơn',
                  '${widget.bookings.length}',
                ),

                const Divider(height: 24),

                for (var i = 0;
                    i < widget.bookings.length;
                    i++) ...[
                  _infoRow(
                    'Đơn ${i + 1}',
                    '#${widget.bookings[i].id}',
                  ),

                  const SizedBox(height: 8),

                  _infoRow(
                    'Biển số',
                    widget.bookings[i].plate,
                  ),

                  _infoRow(
                    'Tiền gửi',
                    '${_formatPrice(
                      widget.bookings[i].totalPrice,
                    )} đ',
                  ),

                  if (i < widget.bookings.length - 1)
                    const Divider(height: 24),
                ],

                const Divider(height: 24),

                _infoRow(
                  'Trạng thái',
                  'Chờ thanh toán',
                ),

                const Divider(height: 24),

                _infoRow(
                  'Tổng tiền',
                  '${_formatPrice(_totalPrice)} đ',
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // =================================
          // MÃ QR MÔ PHỎNG
          // =================================

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              border: Border.all(
                color: cs.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  color: Colors.white,
                  child: QrImageView(
                    data: _isMultiple
                        ? 'PARKING_GROUP_PAYMENT_${_bookingIds.join('_')}'
                        : 'PARKING_PAYMENT_${_bookingIds.first}',
                    version: QrVersions.auto,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Mã QR thanh toán mô phỏng',
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                Text(
                  _isMultiple
                      ? 'Mã QR dùng chung cho ${widget.bookings.length} đơn.'
                      : 'Mã QR của đơn đặt chỗ.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // =================================
          // THÔNG BÁO
          // =================================

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Đây là chức năng thanh toán mô phỏng '
              'phục vụ đồ án. Không phát sinh giao dịch '
              'ngân hàng thực tế.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cs.onSecondaryContainer,
              ),
            ),
          ),

          const SizedBox(height: 24),

          // =================================
          // XÁC NHẬN THANH TOÁN
          // =================================

          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _loading
                  ? null
                  : _confirmPayment,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.check_circle_outline,
                    ),
              label: Text(
                _loading
                    ? 'Đang xác nhận...'
                    : 'Xác nhận đã thanh toán',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value,
  ) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================
  // THANH TOÁN THÀNH CÔNG
  // =========================================

  Widget _buildSuccess(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              size: 100,
              color: Colors.green,
            ),

            const SizedBox(height: 24),

            Text(
              'Thanh toán thành công!',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _isMultiple
                  ? 'Đã thanh toán thành công '
                      '${widget.bookings.length} đơn đặt chỗ.'
                  : 'Đơn đặt chỗ $_bookingCode '
                      'đã được thanh toán thành công.',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            for (final booking in widget.bookings)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 4,
                ),
                child: Text(
                  'Đơn #${booking.id} - ${booking.plate}',
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: 8),

            Text(
              'Tổng tiền: ${_formatPrice(_totalPrice)} đ',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Cảm ơn bạn đã sử dụng dịch vụ.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinishButton() {
    return SafeArea(
      minimum: const EdgeInsets.all(24),
      child: SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: () {
            Navigator.pop<Booking>(
              context,
              widget.bookings.first,
            );
          },
          icon: const Icon(Icons.arrow_back),
          label: const Text('Hoàn tất'),
        ),
      ),
    );
  }
}
