import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InactiveAccountException implements Exception {
  final String message;
  InactiveAccountException([this.message = 'USER_INACTIVE']);
  @override
  String toString() => message;
}

class ApiService {
  static const String _cachePrefix = 'mypoysha_api_cache_v1_';

  final Dio _dio;
  final Set<String> _loadedFromNetwork = {};
  final Set<String> _bypassCacheOnce = {};
  Future<void>? _warmupInFlight;

  ApiService()
      : _dio = Dio(BaseOptions(
        //  baseUrl: kIsWeb ? 'http://127.0.0.1:8080/api' : 'http://192.168.0.110:8080/api',

          baseUrl: 'https://mypoysha.onrender.com/api',
          connectTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(seconds: 45),
        )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          options.headers['Authorization'] = 'Bearer ${session.accessToken}';
        }
        return handler.next(options);
      },
      onError: (DioException err, handler) {
        if (err.response?.statusCode == 403 &&
            err.response?.data?.toString().contains('USER_INACTIVE') == true) {
          return handler.reject(
            DioException(
              requestOptions: err.requestOptions,
              response: err.response,
              type: err.type,
              error: InactiveAccountException(),
            ),
          );
        }
        return handler.next(err);
      },
    ));
  }

  // Auth & Account Status API
  Future<bool> checkEmailExists(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return false;

    // 1. Direct ultra-fast check via Supabase profiles (instant, never sleeps)
    try {
      final res = await Supabase.instance.client
          .from('profiles')
          .select('id')
          .ilike('email', cleanEmail)
          .maybeSingle();
      if (res != null) {
        return true;
      }
    } catch (e) {
      debugPrint('Supabase profile check error: $e');
    }

    // 2. Authoritative check via Backend API
    try {
      final response = await _dio.get(
        '/public/auth/check-email',
        queryParameters: {'email': cleanEmail},
      );
      if (response.statusCode == 200 && response.data is Map) {
        return response.data['exists'] == true;
      }
    } catch (e) {
      debugPrint('Backend check-email error: $e');
      rethrow;
    }
    return false;
  }

  /// Wakes up the backend server in the background without blocking UI.
  Future<void> warmupServer() {
    if (_warmupInFlight != null) return _warmupInFlight!;
    final healthUrl = _dio.options.baseUrl.replaceFirst(RegExp(r'/api/?$'), '/health');
    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 45),
      receiveTimeout: const Duration(seconds: 45),
    ));
    _warmupInFlight = dio.get(healthUrl).then<void>((_) {}).catchError((_) {}).whenComplete(() {
      _warmupInFlight = null;
    });
    return _warmupInFlight!;
  }

  void markRefreshAll() {
    _bypassCacheOnce.addAll(['dashboard', 'transactions', 'loans', 'plans', 'monthly_trend', '__cat_all__']);
  }

  void markRefreshKey(String key) {
    _bypassCacheOnce.add(key);
  }

  static Future<void> clearAllCache() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_cachePrefix)).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  void resetSessionMemory() {
    _loadedFromNetwork.clear();
    _bypassCacheOnce.clear();
  }

  String? get _currentUserId => Supabase.instance.client.auth.currentUser?.id;

  Future<T?> _readCache<T>(String key) async {
    final uid = _currentUserId;
    if (uid == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix${uid}_$key');
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as T;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, dynamic value) async {
    final uid = _currentUserId;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cachePrefix${uid}_$key', jsonEncode(value));
    } catch (_) {}
  }

  Stream<T> streamWithCache<T>(String cacheKey, Future<T> Function() fetcher) async* {
    bool bypass = _bypassCacheOnce.remove(cacheKey);
    if (!bypass && cacheKey.startsWith('cat_') && _bypassCacheOnce.remove('__cat_all__')) {
      bypass = true;
    }

    bool emittedCache = false;
    if (!bypass && !_loadedFromNetwork.contains(cacheKey)) {
      final cached = await _readCache<T>(cacheKey);
      if (cached != null) {
        emittedCache = true;
        yield cached;
      }
    }

    try {
      final fresh = await fetcher();
      _loadedFromNetwork.add(cacheKey);
      await _writeCache(cacheKey, fresh);
      yield fresh;
    } catch (e) {
      if (!emittedCache) {
        rethrow;
      }
    }
  }

  Future<bool> checkAccountStatus() async {
    final user = Supabase.instance.client.auth.currentUser;
    // 1. Instant direct check via Supabase profiles (always-on, zero Render cold-start wait)
    if (user != null) {
      try {
        final res = await Supabase.instance.client
            .from('profiles')
            .select('is_active')
            .eq('id', user.id)
            .maybeSingle();
        if (res != null && res['is_active'] != null) {
          final active = res['is_active'] as bool;
          if (!active) {
            throw InactiveAccountException();
          }
          return active;
        }
      } catch (e) {
        if (e is InactiveAccountException) rethrow;
        debugPrint('Supabase account status check fallback: $e');
      }
    }

    // 2. Fallback to Backend API if needed
    try {
      final response = await _dio.get('/auth/status');
      if (response.data is Map && response.data['active'] != null) {
        final active = response.data['active'] as bool;
        if (!active) {
          throw InactiveAccountException();
        }
        return active;
      }
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 403 ||
          (e.response?.data?.toString().contains('USER_INACTIVE') == true)) {
        throw InactiveAccountException();
      }
      rethrow;
    }
  }

  // Admin Console APIs
  Future<List<dynamic>> getAdminUsers() async {
    final response = await _dio.get('/admin/users');
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> toggleAdminUserStatus(String userId) async {
    final response = await _dio.post('/admin/users/$userId/toggle-status');
    return response.data as Map<String, dynamic>;
  }

  Future<void> deleteAdminUserData(String userId, {String? month}) async {
    await _dio.delete(
      '/admin/users/$userId/data',
      queryParameters: (month != null && month.isNotEmpty) ? {'month': month} : null,
    );
  }

  Future<void> deleteAdminUser(String userId) async {
    await _dio.delete('/admin/users/$userId');
  }

  // Dashboard API
  Future<Map<String, dynamic>> getDashboard() async {
    final response = await _dio.get('/dashboard');
    return response.data;
  }

  // Transactions API
  Future<List<dynamic>> getTransactions() async {
    final response = await _dio.get('/transactions');
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> createTransaction(Map<String, dynamic> data) async {
    final response = await _dio.post('/transactions', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> updateTransaction(String id, Map<String, dynamic> data) async {
    final response = await _dio.put('/transactions/$id', data: data);
    return response.data;
  }

  Future<void> deleteTransaction(String id) async {
    await _dio.delete('/transactions/$id');
  }

  // Loans API
  Future<List<dynamic>> getLoans() async {
    final response = await _dio.get('/loans');
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> createLoan(Map<String, dynamic> data) async {
    final response = await _dio.post('/loans', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> updateLoan(String loanId, Map<String, dynamic> data) async {
    final response = await _dio.put('/loans/$loanId', data: data);
    return response.data;
  }

  Future<void> recordLoanPayment(String loanId, Map<String, dynamic> data) async {
    await _dio.post('/loans/$loanId/payments', data: data);
  }

  // Plans API
  Future<List<dynamic>> getPlans() async {
    final response = await _dio.get('/plans');
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> data) async {
    final response = await _dio.post('/plans', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> updatePlan(String id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put('/plans/$id', data: data);
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 405) {
        await deletePlan(id);
        return await createPlan(data);
      }
      rethrow;
    }
  }

  Future<void> deletePlan(String id) async {
    await _dio.delete('/plans/$id');
  }

  // Reports API
  Future<List<dynamic>> getMonthlyTrend({int months = 6}) async {
    final response = await _dio.get('/reports/monthly-trend', queryParameters: {'months': months});
    return response.data as List<dynamic>;
  }

  Future<List<dynamic>> getCategoryBreakdown(String month, {String type = 'expense'}) async {
    final response = await _dio.get('/reports/category-breakdown', queryParameters: {'month': month, 'type': type});
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> getMonthlyStatement(String month) async {
    final response = await _dio.get('/reports/monthly-statement', queryParameters: {'month': month});
    return response.data as Map<String, dynamic>;
  }
}

final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});
