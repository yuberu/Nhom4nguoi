import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const String _envUrl = String.fromEnvironment('API_URL');
  static const String _prodUrl = 'https://<ten-app>.onrender.com/api';

  static String get baseUrl {
    if (_envUrl.isNotEmpty) return _envUrl;          // luôn ưu tiên --dart-define
    if (kReleaseMode) return _prodUrl;               // bản release → Render
    if (kIsWeb) return 'http://localhost:3000/api';  // dev trên Chrome
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api';             // dev trên Android emulator
    }
    return 'http://localhost:3000/api';              // iOS simulator, desktop
  }

  static const Duration timeout = Duration(seconds: 60);
}