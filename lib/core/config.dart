class AppConfig {
  AppConfig._();

  // =========================================
  // CẤU HÌNH API
  // =========================================

  static const String _envUrl =
      String.fromEnvironment('API_URL');

  // API Render chính thức của nhóm
  static const String _prodUrl =
      'https://bai-giu-xe.onrender.com/api';

  // =========================================
  // API BASE URL
  // =========================================

  static String get baseUrl {
    // Ưu tiên URL truyền khi chạy Flutter
    // bằng --dart-define=API_URL=...
    if (_envUrl.trim().isNotEmpty) {
      return _envUrl.trim();
    }

    // Mặc định dùng Render trên tất cả thiết bị
    return _prodUrl;
  }

  // =========================================
  // TIMEOUT
  // =========================================

  // Render Free có thể mất thời gian khởi động
  static const Duration timeout =
      Duration(seconds: 60);
}