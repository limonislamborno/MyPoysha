import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class AuthService {
  static const String lastActivityKey = 'mypoysha_last_activity_ms';
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;

  static Future<void> recordActivityTimestamp([DateTime? time]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(lastActivityKey, (time ?? DateTime.now()).millisecondsSinceEpoch);
  }

  static Future<int?> getLastActivityTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(lastActivityKey);
  }

  static Future<void> clearActivityTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(lastActivityKey);
  }

  Future<void> sendOtp(String email) async {
    await _supabase.auth.signInWithOtp(
      email: email,
      shouldCreateUser: true,
    );
  }

  Future<AuthResponse> verifyOtp(String email, String token, {bool isReset = false}) async {
    if (isReset) {
      final res = await _supabase.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.recovery,
      );
      await recordActivityTimestamp();
      return res;
    }
    
    try {
      final res = await _supabase.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.magiclink, // For returning users
      );
      await recordActivityTimestamp();
      return res;
    } catch (e) {
      // If magiclink fails, it might be a brand new user, so the token is a signup token
      final res = await _supabase.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.signup, // For new users
      );
      await recordActivityTimestamp();
      return res;
    }
  }

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<AuthResponse> login(String email, String password) async {
    final res = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    await recordActivityTimestamp();
    return res;
  }

  Future<void> resetPasswordForEmail(String email) async {
    await _supabase.auth.resetPasswordForEmail(email);
  }

  Future<void> logout() async {
    await clearActivityTimestamp();
    await ApiService.clearAllCache();
    await _supabase.auth.signOut();
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});
