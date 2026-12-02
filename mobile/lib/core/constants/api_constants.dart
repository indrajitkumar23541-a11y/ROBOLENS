import 'package:flutter/foundation.dart';

class ApiConstants {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) return 'http://localhost:8000/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  static String get serverOrigin {
    final uri = Uri.parse(baseUrl);
    return '${uri.scheme}://${uri.authority}';
  }

  static String resolveMediaUrl(String pathOrUrl) {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    return '$serverOrigin$pathOrUrl';
  }

  // Auth endpoints
  static const String register = "/auth/register";
  static const String login = "/auth/login";
  static const String refresh = "/auth/refresh";
  static const String logout = "/auth/logout";
  static const String profile = "/auth/users/me";
  static const String forgotPassword = "/auth/forgot-password";
  static const String verifyOtp = "/auth/verify-otp";
  static const String resetPassword = "/auth/reset-password";

  // Task endpoints
  static const String tasks = "/tasks";

  // Submission & Upload endpoints
  static const String submissions = "/submissions";

  // Reviews endpoints
  static const String reviews = "/reviews";

  // Datasets endpoints
  static const String datasets = "/datasets";

  // TikTok Reels & Motion Capture endpoints
  static const String reels = "/reels";
}
