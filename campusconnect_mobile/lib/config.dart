import 'package:flutter/foundation.dart';

// lib/config.dart — environment-based and platform-aware configuration
class AppConfig {
  static const String _envUrl = String.fromEnvironment("BASE_URL");

  // The first request to a sleeping Render service can take over a minute.
  static const Duration webTimeout = Duration(seconds: 90);

  static String get baseUrl {
    if (kIsWeb && kReleaseMode) {
      final api = Uri.tryParse(_envUrl);
      if (api == null || api.scheme != 'https' || api.host.isEmpty ||
          api.userInfo.isNotEmpty || api.path != '/api/v1' ||
          api.hasQuery || api.hasFragment ||
          const {'localhost', '127.0.0.1', '0.0.0.0', '::1'}.contains(api.host)) {
        throw StateError('Set BASE_URL to your Render HTTPS origin plus /api/v1.');
      }
    }
    if (_envUrl.isNotEmpty) return _envUrl;
    // Android emulator requires 10.0.2.2 to access host machine
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return "http://10.0.2.2:8000/api/v1";
    }
    // Windows desktop, web browser, macOS, Linux use localhost
    return "http://127.0.0.1:8000/api/v1";
  }
}

