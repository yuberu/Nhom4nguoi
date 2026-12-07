
import 'package:flutter/material.dart';

import '../core/token_storage.dart';
import '../core/api_client.dart';
import '../services/parking_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final ParkingService _service = ParkingService();

  String? _errorMessage;
  bool _checking = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  // =========================================
  // KIỂM TRA PHIÊN ĐĂNG NHẬP
  // =========================================

  Future<void> _bootstrap() async {
    if (!mounted || _checking || _navigated) return;

    setState(() {
      _checking = true;
      _errorMessage = null;
    });

    try {
      // 1. Đọc JWT đã lưu.
      final token = await TokenStorage.read();

      if (!mounted) return;

      // 2. Chưa có JWT: chuyển đến Login.
      if (token == null || token.trim().isEmpty) {
        await TokenStorage.clear();

        if (!mounted) return;

        _goToLogin();
        return;
      }

      // 3. Xác thực JWT với Backend.
      await _service.me();

      if (!mounted) return;

      // 4. Phiên hợp lệ: vào giao diện khách hàng.
      _goToHome();

    } on ApiException catch (e) {
      if (!mounted) return;

      // 401 đã được ApiClient xử lý:
      // Xóa JWT và gọi callback trong main.dart.
      if (e.statusCode == 401) {
        return;
      }

      // 403 hoặc lỗi Backend:
      // Không tự ý xóa JWT.
      setState(() {
        _checking = false;
        _errorMessage = e.message;
      });

    } catch (_) {
      if (!mounted) return;

      // Lỗi không xác định: giữ JWT.
      setState(() {
        _checking = false;
        _errorMessage =
            'Không thể kiểm tra phiên đăng nhập. Vui lòng thử lại.';
      });
    }
  }

  // =========================================
  // ĐIỀU HƯỚNG
  // =========================================

  void _goToLogin() {
    if (!mounted || _navigated) return;

    _navigated = true;

    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login',
      (route) => false,
    );
  }

  void _goToHome() {
    if (!mounted || _navigated) return;

    _navigated = true;

    Navigator.pushNamedAndRemoveUntil(
      context,
      '/home',
      (route) => false,
    );
  }

  // =========================================
  // THỬ LẠI
  // =========================================

  void _retry() {
    if (_checking || _navigated) return;

    _bootstrap();
  }

  // =========================================
  // GIAO DIỆN
  // =========================================

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_parking,
                    size: 72,
                    color: cs.primary,
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'Bãi xe thông minh',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge,
                  ),

                  const SizedBox(height: 24),

                  if (_checking) ...[
                    const CircularProgressIndicator(),

                    const SizedBox(height: 12),

                    const Text(
                      'Đang kiểm tra phiên đăng nhập...',
                    ),
                  ] else ...[
                    Icon(
                      Icons.wifi_off,
                      size: 48,
                      color: cs.error,
                    ),

                    const SizedBox(height: 16),

                    Text(
                      'Không thể kết nối',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium,
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _errorMessage ??
                          'Vui lòng kiểm tra kết nối mạng.',
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 24),

                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),

                    const SizedBox(height: 8),

                    TextButton(
                      onPressed: _goToLogin,
                      child: const Text(
                        'Đến trang đăng nhập',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
