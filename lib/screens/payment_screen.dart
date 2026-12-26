import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/booking.dart';
import '../services/parking_service.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.booking,
  });

  final Booking booking;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final ParkingService _service = ParkingService();

  Uint8List? _qrBytes;
  num? _amount;
  Timer? _timer;

  bool _loading = true;
  bool _checking = false;
  bool _paid = false;

  String? _error;
  String _status = 'CHO_THANH_TOAN';

  int get _bookingId =>
      int.tryParse('${widget.booking.id}') ?? 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // =========================================
  // KHỞI TẠO THANH TOÁN
  // =========================================

  Future<void> _initialize() async {
    await _checkPaymentStatus();

    if (!mounted || _paid) return;

    await _loadQr();

    if (!mounted || _paid) return;

    _startPolling();
  }

  // =========================================
  // TẠO MÃ QR
  // =========================================

  Future<void> _loadQr() async {
    if (_bookingId <= 0) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Mã đặt chỗ không hợp lệ.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final payment =
          await _service.createPayment(_bookingId);

      String base64Image =
          payment['anh_qr']?.toString() ?? '';

      if (base64Image.contains(',')) {
        base64Image = base64Image.split(',').last;
      }

      if (base64Image.isEmpty) {
        throw const FormatException();
      }

      final bytes = base64Decode(base64Image);

      final amount = num.tryParse(
        payment['tong_tien']?.toString() ?? '',
      );

      if (!mounted || _paid) return;

      setState(() {
        _qrBytes = bytes;
        _amount = amount;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && !_paid) {
        setState(() => _error = e.message);
      }
    } on FormatException {
      if (mounted && !_paid) {
        setState(() {
          _error = 'Dữ liệu mã QR không hợp lệ.';
        });
      }
    } catch (_) {
      if (mounted && !_paid) {
        setState(() {
          _error = 'Không thể tải mã QR.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // =========================================
  // TỰ ĐỘNG KIỂM TRA THANH TOÁN
  // =========================================

  void _startPolling() {
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkPaymentStatus(),
    );
  }

  Future<void> _checkPaymentStatus() async {
    if (_checking || _paid || _bookingId <= 0) {
      return;
    }

    _checking = true;

    try {
      final result =
          await _service.getPaymentStatus(_bookingId);

      final data = result['data'] is Map
          ? Map<String, dynamic>.from(result['data'])
          : result;

      final status =
          (data['trang_thai'] ?? data['trangThai'] ?? '')
              .toString()
              .toUpperCase();

      if (!mounted || status.isEmpty) return;

      setState(() {
        _status = status;
      });

      if (status == 'DA_THANH_TOAN' ||
          status == 'DANG_GUI' ||
          status == 'HOAN_THANH') {
        _timer?.cancel();

        setState(() {
          _paid = true;
          _loading = false;
        });
      } else if (status == 'DA_HUY') {
        _timer?.cancel();

        setState(() {
          _loading = false;
          _error = 'Đơn đặt chỗ đã bị hủy.';
        });
      }
    } catch (_) {
      // Lỗi mạng tạm thời: tiếp tục kiểm tra ở lần sau.
    } finally {
      _checking = false;
    }
  }

  // =========================================
  // ĐỊNH DẠNG
  // =========================================

  String _formatPrice(num value) {
    return value.round().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  String _statusText() {
    switch (_status) {
      case 'DA_THANH_TOAN':
        return 'Đã thanh toán';
      case 'DANG_GUI':
        return 'Đang gửi xe';
      case 'HOAN_THANH':
        return 'Hoàn thành';
      case 'DA_HUY':
        return 'Đã hủy';
      default:
        return 'Chờ thanh toán';
    }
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
      bottomNavigationBar:
          _paid ? _buildFinishButton() : null,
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
          const Text(
            'Quét mã QR bằng ứng dụng ngân hàng.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          // Thông tin đơn hàng
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _infoRow('Mã đơn', '#$_bookingId'),
                const Divider(height: 24),
                _infoRow('Trạng thái', _statusText()),
                if (_amount != null) ...[
                  const Divider(height: 24),
                  _infoRow(
                    'Tổng tiền',
                    '${_formatPrice(_amount!)} đ',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Mã QR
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
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(60),
                    child: CircularProgressIndicator(),
                  )
                else if (_error != null) ...[
                  Icon(
                    Icons.error_outline,
                    size: 48,
                    color: cs.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                  ),
                  if (_status != 'DA_HUY') ...[
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: _loadQr,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ] else if (_qrBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _qrBytes!,
                      width: 240,
                      height: 240,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) {
                        return const Text(
                          'Không thể hiển thị ảnh QR.',
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Mã QR thanh toán SePay',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Trạng thái chờ thanh toán
          if (_error == null && !_loading)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Đang chờ thanh toán...',
                    style: TextStyle(
                      color: cs.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hệ thống sẽ tự động xác nhận sau khi '
                    'nhận được thông báo từ SePay. '
                    'Bạn không cần xác nhận thủ công.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: cs.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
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
      child: Padding(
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
              'Đơn đặt chỗ #$_bookingId đã được '
              'thanh toán thành công.',
              textAlign: TextAlign.center,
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
            Navigator.pop(context);
          },
          icon: const Icon(Icons.arrow_back),
          label: const Text('Hoàn tất'),
        ),
      ),
    );
  }
}