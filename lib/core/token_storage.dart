
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Quản lý JWT Token bằng bộ nhớ bảo mật.
class TokenStorage {
  TokenStorage._();

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _key = 'auth_token';

  /// Đọc JWT.
  static Future<String?> read() async {
    final token = await _storage.read(key: _key);

    if (token == null || token.trim().isEmpty) {
      return null;
    }

    return token;
  }

  /// Lưu JWT.
  static Future<void> save(String token) async {
    final value = token.trim();

    if (value.isEmpty) {
      throw ArgumentError(
        'JWT Token không được để trống.',
      );
    }

    await _storage.write(
      key: _key,
      value: value,
    );
  }

  /// Xóa JWT khi đăng xuất hoặc phiên hết hạn.
  static Future<void> clear() async {
    await _storage.delete(key: _key);
  }

  /// Kiểm tra đã có JWT hay chưa.
  static Future<bool> hasToken() async {
    final token = await read();

    return token != null;
  }
}
