class ApiConstants {
  // Physical Device (Wi-Fi): http://10.83.134.3:8000/api/v1
  // Android Emulator: http://10.0.2.2:8000/api/v1
  // iOS Simulator / Desktop: http://127.0.0.1:8000/api/v1
  static const String baseUrl = "http://10.83.134.3:8000/api/v1";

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
