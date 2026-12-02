import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();
  static const _keyAccessToken = 'robolens_access_token';
  static const _keyRefreshToken = 'robolens_refresh_token';
  static const _keyPin = 'robolens_security_pin';

  static const _prefOnboardingDone = 'robolens_onboarding_done';
  static const _prefInterests = 'robolens_interests';
  static const _prefRoleIntent = 'robolens_role_intent';
  static const _prefBirthday = 'robolens_birthday';
  static const _prefUsername = 'robolens_username';
  static const _prefPhone = 'robolens_phone';
  static const _prefRegion = 'robolens_region';
  static const _prefBiometric = 'robolens_biometric_enabled';

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _keyAccessToken, value: accessToken);
    await _storage.write(key: _keyRefreshToken, value: refreshToken);
  }

  static Future<String?> getAccessToken() async {
    return await _storage.read(key: _keyAccessToken);
  }

  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _keyRefreshToken);
  }

  static Future<void> clearTokens() async {
    await _storage.delete(key: _keyAccessToken);
    await _storage.delete(key: _keyRefreshToken);
  }

  static Future<void> savePin(String pin) async {
    await _storage.write(key: _keyPin, value: pin);
  }

  static Future<String?> getPin() async {
    return await _storage.read(key: _keyPin);
  }

  static Future<void> setOnboardingDone(bool done) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefOnboardingDone, done);
  }

  static Future<bool> isOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefOnboardingDone) ?? false;
  }

  static Future<void> saveInterests(List<String> interests) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefInterests, interests);
  }

  static Future<List<String>> getInterests() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_prefInterests) ?? [];
  }

  static Future<void> saveProfileExtras({
    String? roleIntent,
    String? birthday,
    String? username,
    String? phone,
    String? region,
    bool? biometricEnabled,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (roleIntent != null) await prefs.setString(_prefRoleIntent, roleIntent);
    if (birthday != null) await prefs.setString(_prefBirthday, birthday);
    if (username != null) await prefs.setString(_prefUsername, username);
    if (phone != null) await prefs.setString(_prefPhone, phone);
    if (region != null) await prefs.setString(_prefRegion, region);
    if (biometricEnabled != null) await prefs.setBool(_prefBiometric, biometricEnabled);
  }

  static Future<Map<String, dynamic>> getProfileExtras() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'role_intent': prefs.getString(_prefRoleIntent) ?? 'Contributor',
      'birthday': prefs.getString(_prefBirthday) ?? '',
      'username': prefs.getString(_prefUsername) ?? '',
      'phone': prefs.getString(_prefPhone) ?? '',
      'region': prefs.getString(_prefRegion) ?? 'India',
      'biometric_enabled': prefs.getBool(_prefBiometric) ?? false,
    };
  }
}
