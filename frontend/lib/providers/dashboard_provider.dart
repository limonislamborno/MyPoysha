import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';

final dashboardProvider = StreamProvider<Map<String, dynamic>>((ref) {
  final api = ref.read(apiServiceProvider);
  return api.streamWithCache<Map<String, dynamic>>('dashboard', () async {
    final data = await api.getDashboard();
    return Map<String, dynamic>.from(data);
  });
});

final transactionsProvider = StreamProvider<List<dynamic>>((ref) {
  final api = ref.read(apiServiceProvider);
  return api.streamWithCache<List<dynamic>>('transactions', () async {
    return await api.getTransactions();
  });
});

final loansProvider = StreamProvider<List<dynamic>>((ref) {
  final api = ref.read(apiServiceProvider);
  return api.streamWithCache<List<dynamic>>('loans', () async {
    return await api.getLoans();
  });
});

final plansProvider = StreamProvider<List<dynamic>>((ref) {
  final api = ref.read(apiServiceProvider);
  return api.streamWithCache<List<dynamic>>('plans', () async {
    return await api.getPlans();
  });
});

final monthlyTrendProvider = StreamProvider<List<dynamic>>((ref) {
  final api = ref.read(apiServiceProvider);
  return api.streamWithCache<List<dynamic>>('monthly_trend', () async {
    return await api.getMonthlyTrend();
  });
});

final categoryBreakdownProvider = StreamProvider.family<List<dynamic>, String>((ref, query) {
  final api = ref.read(apiServiceProvider);
  final parts = query.split(':');
  final month = parts[0];
  final type = parts.length > 1 ? parts[1] : 'expense';
  return api.streamWithCache<List<dynamic>>('cat_${month}_$type', () async {
    return await api.getCategoryBreakdown(month, type: type);
  });
});

final adminUsersProvider = FutureProvider<List<dynamic>>((ref) async {
  final api = ref.read(apiServiceProvider);
  return await api.getAdminUsers();
});

final transactionFilterProvider = StateProvider<String>((ref) => 'all');
final loanTabProvider = StateProvider<String>((ref) => 'lent');
