import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

class InactiveAccountException implements Exception {
  final String message;
  InactiveAccountException([this.message = 'USER_INACTIVE']);
  @override
  String toString() => message;
}

class ApiService {
  final Dio _dio;

  ApiService()
      : _dio = Dio(BaseOptions(
          //baseUrl: kIsWeb ? 'http://127.0.0.1:8080/api' : 'http://192.168.0.110:8080/api',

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

  Future<bool> checkAccountStatus() async {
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
