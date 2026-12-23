
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../models/booking.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';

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

  Timer? _timer;

  String? _qrUrl;
  String? _paymentCode;
  String? _error;
  String? _qrError;

  bool _loading = true;
  bool _qrLoading = true;
  bool _paid = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _createQr();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // =========================================
  // TẠO MÃ THANH TOÁN
  // =========================================

  Future<void> _createQr() async {
    _timer?.cancel();

    if (!mounted) return;

    setState(() {
      _loading = true;
      _qrLoading = true;
      _error = null;
      _qrError = null;
      _qrUrl = null;
      _paymentCode = null;
      _paid = false;
    });

    try {
      final data = await _service.createPayment(
        widget.booking.id,
      );

      if (!mounted) return;

      final paymentStatus =
          data['trang_thai_thanh_toan']?.toString();

      final isPaid = data['da_thanh_toan'] == true ||
          paymentStatus == 'da_thanh_toan';

      if (isPaid) {
        setState(() {
          _paid = true;
          _loading = false;
        });
        return;
      }

      final rawQrUrl =
          data['qr_url'] ?? data['qrUrl'];

      final rawPaymentCode =
          data['ma_thanh_toan'] ?? data['paymentCode'];

      final qrUrl = rawQrUrl?.toString().trim();

      if (qrUrl != null && qrUrl.isNotEmpty) {
        final uri = Uri.tryParse(qrUrl);

        if (uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.isNotEmpty) {
          _qrUrl = qrUrl;
        } else {
          _qrError = 'Đường dẫn ảnh QR không hợp lệ.';
        }
      } else {
        _qrError = 'Backend không trả về đường dẫn ảnh QR.';
      }

      setState(() {
        _paymentCode = rawPaymentCode?.toString();
        _loading = false;
        _qrLoading = _qrUrl != null;
      });

      debugPrint('PAYMENT RESPONSE: $data');
      debugPrint('QR URL: $_qrUrl');

      _startChecking();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      debugPrint('CREATE PAYMENT ERROR: $e');

      setState(() {
        _error = 'Không thể tạo mã QR thanh toán: $e';
        _loading = false;
      });
    }
  }

  // =========================================
  // TỰ ĐỘNG KIỂM TRA THANH TOÁN
  // =========================================

  void _startChecking() {
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkPayment(),
    );
  }

  Future<void> _checkPayment() async {
    if (_checking || _paid || !mounted) return;

    _checking = true;

    try {
      final data = await _service.getPaymentStatus(
        widget.booking.id,
      );

      if (!mounted) return;

      final status =
          data['trang_thai_thanh_toan']?.toString();

      if (status == 'da_thanh_toan' ||
          data['da_thanh_toan'] == true) {
        _timer?.cancel();

        setState(() {
          _paid = true;
        });

        showSnack(
          context,
          'Thanh toán thành công!',
        );
      }
    } on ApiException catch (e) {
      debugPrint('CHECK PAYMENT ERROR: ${e.message}');
    } catch (e) {
      debugPrint('CHECK PAYMENT ERROR: $e');
    } finally {
      _checking = false;
    }
  }

  // =========================================
  // SAO CHÉP MÃ THANH TOÁN
  // =========================================

  Future<void> _copyPaymentCode() async {
    final code = _paymentCode;

    if (code == null || code.isEmpty) {
      showSnack(context, 'Không có mã thanh toán.');
      return;
    }

    await Clipboard.setData(
      ClipboardData(text: code),
    );

    if (!mounted) return;

    showSnack(
      context,
      'Đã sao chép mã thanh toán.',
    );
  }

  // =========================================
  // GIAO DIỆN
  // =========================================

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thanh toán VietQR'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _buildBody(booking),
    );
  }

  Widget _buildBody(Booking booking) {
    if (_error != null) {
      return _buildError();
    }

    if (_paid) {
      return _buildSuccess(booking);
    }

    return RefreshIndicator(
      onRefresh: _createQr,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          _buildBookingCard(booking),
          const SizedBox(height: 24),

          // ẢNH QR
          _buildQrCard(),

          const SizedBox(height: 16),

          const Text(
            'Mở ứng dụng ngân hàng và quét mã QR để thanh toán.',
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 20),

          _buildPaymentInformation(),

          const SizedBox(height: 20),

          OutlinedButton.icon(
            onPressed: _checking ? null : _checkPayment,
            icon: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.refresh),
            label: const Text('Kiểm tra thanh toán'),
          ),

          const SizedBox(height: 12),

          TextButton.icon(
            onPressed: _createQr,
            icon: const Icon(Icons.qr_code),
            label: const Text('Tạo lại mã QR'),
          ),
        ],
      ),
    );
  }

  // =========================================
  // THÔNG TIN ĐẶT CHỖ
  // =========================================

  Widget _buildBookingCard(Booking booking) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Text(
              booking.lotName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              '${booking.plate} · ${booking.hours} giờ',
            ),
            const SizedBox(height: 16),
            Text(
              formatVnd(booking.totalPrice),
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // HIỂN THỊ ẢNH QR
  // =========================================

  Widget _buildQrCard() {
    return Center(
      child: Container(
        width: 300,
        height: 300,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: _buildQrContent(),
      ),
    );
  }

  Widget _buildQrContent() {
    if (_qrUrl == null || _qrUrl!.isEmpty) {
      return _buildQrError(
        _qrError ?? 'Không tìm thấy đường dẫn ảnh QR.',
      );
    }

    return Image.network(
      _qrUrl!,
      width: 260,
      height: 260,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }

        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Đang tải mã QR...'),
            ],
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        debugPrint('QR IMAGE ERROR: $error');
        debugPrint('QR IMAGE URL: $_qrUrl');

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_qrLoading) return;

          if (mounted) {
            setState(() {
              _qrLoading = false;
              _qrError = error.toString();
            });
          }
        });

        return _buildQrError(
          'Không tải được ảnh QR.\n'
          'Vui lòng kiểm tra kết nối hoặc đường dẫn QR.',
        );
      },
    );
  }

  Widget _buildQrError(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.qr_code_2,
            size: 55,
            color: Colors.grey,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _createQr,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử tải lại'),
          ),
        ],
      ),
    );
  }

  // =========================================
  // THÔNG TIN THANH TOÁN
  // =========================================

  Widget _buildPaymentInformation() {
    return Card(
      child: Column(
        children: [
          ListTile(
            title: const Text('Mã thanh toán'),
            subtitle: Text(
              _paymentCode ?? 'Chưa có mã thanh toán',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.copy),
              onPressed: _copyPaymentCode,
            ),
          ),
          const Divider(height: 1),
          const ListTile(
            leading: Icon(Icons.sync),
            title: Text('Đang chờ ngân hàng xác nhận'),
            subtitle: Text(
              'Ứng dụng tự động cập nhật khi nhận được tiền.',
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // THANH TOÁN THÀNH CÔNG
  // =========================================

  Widget _buildSuccess(Booking booking) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 76,
            ),
            const SizedBox(height: 16),
            const Text(
              'Thanh toán thành công!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Đơn đặt chỗ #${booking.id} đã được thanh toán.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Hoàn tất'),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // LỖI TẠO THANH TOÁN
  // =========================================

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 55,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            const Text(
              'Không thể tạo thanh toán',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Vui lòng thử lại.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _createQr,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
