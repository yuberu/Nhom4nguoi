
import 'package:flutter/material.dart';

import 'register_screen.dart';
import '../core/api_client.dart';
import '../core/token_storage.dart';
import '../core/validators.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _service = ParkingService();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  // =========================================
  // ĐĂNG NHẬP
  // =========================================

  Future<void> _submit() async {
    if (_loading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      final result = await _service.login(
        _emailCtrl.text.trim(),
        _passCtrl.text,
      );

      if (!mounted) return;

      final role = result.user.role?.trim().toUpperCase();

      // Chỉ cho phép tài khoản khách hàng.
      if (role != 'KHACH') {
        await TokenStorage.clear();

        if (!mounted) return;

        showSnack(
          context,
          'Ứng dụng hiện chỉ hỗ trợ tài khoản khách hàng.',
        );

        return;
      }

      // Đăng nhập thành công:
      // Đặt lại trạng thái phiên của ApiClient.
      ApiClient.instance.resetSession();

      if (!mounted) return;

      // JWT đã được ParkingService.login() lưu.
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/home',
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      showSnack(context, e.message);
    } catch (e) {
      if (!mounted) return;

      showSnack(
        context,
        'Đã xảy ra lỗi khi đăng nhập. Vui lòng thử lại.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =========================================
  // MỞ ĐĂNG KÝ
  // =========================================

  Future<void> _openRegister() async {
    if (_loading) return;

    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(
        builder: (_) => const RegisterScreen(),
      ),
    );

    if (!mounted) return;

    if (email != null && email.isNotEmpty) {
      _emailCtrl.text = email;
      _passCtrl.clear();

      showSnack(
        context,
        'Đăng ký thành công, hãy đăng nhập.',
      );
    }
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
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.local_parking,
                      size: 72,
                      color: cs.primary,
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Đăng nhập',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium,
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Bãi xe thông minh',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium,
                    ),

                    const SizedBox(height: 28),

                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.email,
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(
                          Icons.email_outlined,
                        ),
                      ),
                      validator: Validators.email,
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      autofillHints: const [
                        AutofillHints.password,
                      ],
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscure = !_obscure;
                            });
                          },
                        ),
                      ),
                      validator: Validators.password,
                    ),

                    const SizedBox(height: 24),

                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Đăng nhập'),
                    ),

                    const SizedBox(height: 8),

                    TextButton(
                      onPressed:
                          _loading ? null : _openRegister,
                      child: const Text(
                        'Chưa có tài khoản? Đăng ký',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
