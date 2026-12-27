import 'package:flutter/material.dart';

import 'register_screen.dart';
import '../core/api_client.dart';
import '../core/token_storage.dart';
import '../core/validators.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';

const Color _primaryBlue = Color(0xFF3F4998);
const Color _darkText = Color(0xFF17213D);
const Color _mutedText = Color(0xFF73798C);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _usernameCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  final _service = ParkingService();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _usernameCtrl.dispose();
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
        _usernameCtrl.text.trim(),
        _passCtrl.text,
      );

      if (!mounted) return;

    final role = result.user.role?.trim().toUpperCase();

debugPrint('Vai trò người dùng: $role');

      // Hỗ trợ cả dữ liệu cũ và dữ liệu backend Render.
      if (role != 'KHACH' && role != 'KHACH_HANG') {
        await TokenStorage.clear();

        if (!mounted) return;

        showSnack(
          context,
          'Ứng dụng hiện chỉ hỗ trợ tài khoản khách hàng.',
        );

        return;
      }

      ApiClient.instance.resetSession();

      if (!mounted) return;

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
  // MỞ MÀN HÌNH ĐĂNG KÝ
  // =========================================

  Future<void> _openRegister() async {
    if (_loading) return;

    final identifier = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(
        builder: (_) => const RegisterScreen(),
      ),
    );

    if (!mounted) return;

    if (identifier != null && identifier.isNotEmpty) {
      _usernameCtrl.text = identifier;
      _passCtrl.clear();

      showSnack(
        context,
        'Đăng ký thành công, hãy đăng nhập.',
      );
    }
  }

  // =========================================
  // VALIDATE TÊN ĐĂNG NHẬP
  // =========================================

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập tên đăng nhập hoặc email';
    }

    return null;
  }

  // =========================================
  // GIAO DIỆN Ô NHẬP
  // =========================================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF9297A6),
        fontSize: 15,
      ),
      prefixIcon: Icon(
        icon,
        color: _mutedText,
        size: 21,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 19,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Color(0xFFE0E2E9),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Color(0xFFE0E2E9),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: _primaryBlue,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Colors.redAccent,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.5,
        ),
      ),
    );
  }

  // =========================================
  // HEADER BÃI XE
  // =========================================

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      height: 300,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        color: _primaryBlue,
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -10,
            top: -35,
            child: Opacity(
              opacity: 0.12,
              child: Icon(
                Icons.local_parking,
                size: 230,
                color: Colors.white,
              ),
            ),
          ),

          Positioned(
            right: 30,
            top: 10,
            child: _parkingDecoration(),
          ),

          Positioned(
            right: 30,
            bottom: -75,
            child: _parkingDecoration(),
          ),

          Positioned(
            left: 28,
            right: 20,
            top: 45,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'P',
                    style: TextStyle(
                      color: _primaryBlue,
                      fontSize: 43,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 23),

                const Text(
                  'Bãi xe thông minh',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Tìm chỗ, đặt chỗ, vào bãi không cần chạm.',
                  style: TextStyle(
                    color: Color(0xFFE0E4FF),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // HỌA TIẾT BÃI ĐỖ XE
  // =========================================

  Widget _parkingDecoration() {
    return SizedBox(
      width: 175,
      height: 145,
      child: Row(
        children: List.generate(
          4,
          (index) => Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(
                horizontal: 4,
              ),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: Colors.white.withValues(alpha: 0.7),
                    width: 2,
                  ),
                  right: BorderSide(
                    color: Colors.white.withValues(alpha: 0.7),
                    width: 2,
                  ),
                ),
              ),
              child: index == 2
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        margin: const EdgeInsets.only(
                          top: 20,
                        ),
                        width: 35,
                        height: 75,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: 0.18,
                          ),
                          borderRadius:
                              BorderRadius.circular(12),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  // =========================================
  // FORM ĐĂNG NHẬP
  // =========================================

  Widget _buildLoginForm() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        26,
        34,
        26,
        28,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(35),
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Đăng nhập',
              style: TextStyle(
                color: _darkText,
                fontSize: 29,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Chào mừng bạn quay lại',
              style: TextStyle(
                color: _mutedText,
                fontSize: 15,
              ),
            ),

            const SizedBox(height: 32),

            // TÊN ĐĂNG NHẬP HOẶC EMAIL

            const Text(
              'Tên đăng nhập hoặc email',
              style: TextStyle(
                color: _darkText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

            TextFormField(
              controller: _usernameCtrl,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.username,
              ],
              decoration: _inputDecoration(
                hint: 'Tên đăng nhập hoặc email',
                icon: Icons.person_outline,
              ),
              validator: _validateUsername,
            ),

            const SizedBox(height: 22),

            // MẬT KHẨU

            const Text(
              'Mật khẩu',
              style: TextStyle(
                color: _darkText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

            TextFormField(
              controller: _passCtrl,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              autofillHints: const [
                AutofillHints.password,
              ],
              decoration: _inputDecoration(
                hint: 'Nhập mật khẩu',
                icon: Icons.lock_outline,
                suffix: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: _mutedText,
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

            const SizedBox(height: 30),

            // NÚT ĐĂNG NHẬP

            SizedBox(
              height: 58,
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  disabledBackgroundColor:
                      _primaryBlue.withValues(
                    alpha: 0.6,
                  ),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 23,
                        height: 23,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'Đăng nhập',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 24),

            // ĐĂNG KÝ TÀI KHOẢN

            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                children: [
                  const Text(
                    'Chưa có tài khoản? ',
                    style: TextStyle(
                      color: _mutedText,
                      fontSize: 15,
                    ),
                  ),
                  GestureDetector(
                    onTap: _loading
                        ? null
                        : _openRegister,
                    child: const Text(
                      'Đăng ký',
                      style: TextStyle(
                        color: _primaryBlue,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _primaryBlue,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),

                    Transform.translate(
                      offset: const Offset(0, -1),
                      child: _buildLoginForm(),
                    ),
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