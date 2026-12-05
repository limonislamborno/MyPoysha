import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../providers/dashboard_provider.dart';
import '../../services/api_service.dart';
import '../../services/pdf_report_service.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTime _selectedDate;
  bool _isGeneratingPdf = false;
  String _catFilter = 'expense'; // 'expense' or 'income'
  bool _userExplicitFilter = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
  }

  String get _currentMonthStr =>
      '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';

  void _previousMonth() {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month - 1);
      _userExplicitFilter = false;
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1);
      _userExplicitFilter = false;
    });
  }

  Future<void> _downloadPdf(BuildContext context, String lang) async {
    setState(() => _isGeneratingPdf = true);
    try {
      final api = ref.read(apiServiceProvider);
      final statement = await api.getMonthlyStatement(_currentMonthStr);

      if (context.mounted) {
        await PdfReportService.generateAndDownloadStatement(
          context: context,
          month: _currentMonthStr,
          statementData: statement,
          lang: lang,
        );
        if (context.mounted) {
          UiUtils.showSuccessPopup(
            context,
            lang == 'bn' ? 'পিডিএফ রিপোর্ট তৈরি হয়েছে' : 'PDF Report Generated',
            icon: LucideIcons.fileText,
            color: AppColors.gold,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang == 'bn' ? 'পিডিএফ তৈরি করতে সমস্যা হয়েছে: $e' : 'Failed to generate PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  Widget _buildFilterPill({required String label, required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF2E1538) : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final txnsAsync = ref.watch(transactionsProvider);
    final trendAsync = ref.watch(monthlyTrendProvider);
    final catAsync = ref.watch(categoryBreakdownProvider('$_currentMonthStr:$_catFilter'));

    final monthLabel = UiUtils.formatMonthYear(_selectedDate, lang);

    // Compute 6-Month Trend Data ending at _selectedDate
    final List<Map<String, dynamic>> computedTrends = [];
    for (int i = 5; i >= 0; i--) {
      final mDate = DateTime(_selectedDate.year, _selectedDate.month - i, 1);
      final ymStr = '${mDate.year}-${mDate.month.toString().padLeft(2, '0')}';
      double inc = 0.0;
      double exp = 0.0;
      if (txnsAsync.hasValue && txnsAsync.value != null) {
        for (final t in txnsAsync.value!) {
          final dateStr = (t['txnDate'] ?? '').toString();
          if (dateStr.startsWith(ymStr)) {
            final rawAmt = t['amount'];
            final amt = (rawAmt is num) ? rawAmt.toDouble() : (double.tryParse(rawAmt?.toString() ?? '0') ?? 0.0);
            final isCarryover = (t['note'] ?? '').toString().toLowerCase().contains('carryover') ||
                (t['categoryId'] ?? '').toString().startsWith('prev_month_');
            if (!isCarryover) {
              if (t['type'] == 'income') {
                inc += amt;
              } else if (t['type'] == 'expense') {
                exp += amt;
              }
            }
          }
        }
      }
      computedTrends.add({
        'month': ymStr,
        'income': inc,
        'expense': exp,
      });
    }

    final hasComputedTrendData = computedTrends.any((t) => (t['income'] as double) > 0 || (t['expense'] as double) > 0);
    List<dynamic> activeTrends = computedTrends;
    if (!hasComputedTrendData && trendAsync.hasValue && trendAsync.value != null && trendAsync.value!.isNotEmpty) {
      activeTrends = List<dynamic>.from(trendAsync.value!);
      while (activeTrends.length < 6) {
        activeTrends.insert(0, {'month': '', 'income': 0, 'expense': 0});
      }
    }

    // Filter transactions for _currentMonthStr
    final monthTxns = (txnsAsync.value ?? []).where((t) {
      final dateStr = (t['txnDate'] ?? '').toString();
      final isCarryover = (t['note'] ?? '').toString().toLowerCase().contains('carryover') ||
          (t['categoryId'] ?? '').toString().startsWith('prev_month_');
      return dateStr.startsWith(_currentMonthStr) && !isCarryover;
    }).toList();

    final monthExpenses = monthTxns.where((t) => t['type'] == 'expense').toList();
    final monthIncomes = monthTxns.where((t) => t['type'] == 'income').toList();

    // Auto-select type if current selected filter has no data but other does
    String effectiveCatFilter = _catFilter;
    if (!_userExplicitFilter) {
      if (effectiveCatFilter == 'expense' && monthExpenses.isEmpty && monthIncomes.isNotEmpty) {
        effectiveCatFilter = 'income';
      } else if (effectiveCatFilter == 'income' && monthIncomes.isEmpty && monthExpenses.isNotEmpty) {
        effectiveCatFilter = 'expense';
      }
    }

    final activeMonthTxns = effectiveCatFilter == 'income' ? monthIncomes : monthExpenses;
    final Map<String, double> catMap = {};
    for (final t in activeMonthTxns) {
      final catId = (t['categoryId'] ?? 'other').toString();
      final rawAmt = t['amount'];
      final amt = (rawAmt is num) ? rawAmt.toDouble() : (double.tryParse(rawAmt?.toString() ?? '0') ?? 0.0);
      catMap[catId] = (catMap[catId] ?? 0.0) + amt;
    }

    List<Map<String, dynamic>> computedCats = catMap.entries.map((e) => {
      'id': e.key,
      'value': e.value,
    }).toList();
    computedCats.sort((a, b) => (b['value'] as double).compareTo(a['value'] as double));

    if (computedCats.isEmpty && catAsync.hasValue && catAsync.value != null && catAsync.value!.isNotEmpty) {
      computedCats = List<Map<String, dynamic>>.from(catAsync.value!);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppTranslations.t('navReports', lang),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'Tiro Bangla'),
              ),
            ],
          ),
        ),

        // Month Selector Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            borderRadius: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.chevronLeft, color: Colors.white, size: 20),
                  onPressed: _previousMonth,
                  tooltip: lang == 'bn' ? 'আগের মাস' : 'Previous Month',
                ),
                Row(
                  children: [
                    const Icon(LucideIcons.calendarDays, color: AppColors.gold, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      monthLabel,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(LucideIcons.chevronRight, color: Colors.white, size: 20),
                  onPressed: _nextMonth,
                  tooltip: lang == 'bn' ? 'পরের মাস' : 'Next Month',
                ),
              ],
            ),
          ),
        ),

        // PDF Download Button
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: GestureDetector(
            onTap: _isGeneratingPdf ? null : () => _downloadPdf(context, lang),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.gold, Color(0xFFF0C563)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: AppColors.gold.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isGeneratingPdf) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Color(0xFF3B1E00), strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      lang == 'bn' ? 'পিডিএফ তৈরি হচ্ছে...' : 'Generating PDF...',
                      style: const TextStyle(color: Color(0xFF3B1E00), fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ] else ...[
                    const Icon(LucideIcons.fileDown, color: Color(0xFF3B1E00), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      lang == 'bn' ? 'পিডিএফ রিপোর্ট ডাউনলোড করুন' : 'Download PDF Report',
                      style: const TextStyle(color: Color(0xFF3B1E00), fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        Expanded(
          child: RefreshIndicator(
            color: AppColors.gold,
            onRefresh: () async {
              ref.read(apiServiceProvider).markRefreshAll();
              await Future.wait([
                ref.refresh(dashboardProvider.future),
                ref.refresh(transactionsProvider.future),
                ref.refresh(monthlyTrendProvider.future),
                ref.refresh(categoryBreakdownProvider('$_currentMonthStr:$_catFilter').future),
              ]);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
              child: Column(
                children: [
                  // 6-Month Trend BarChart Card
                  GlassContainer(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppTranslations.t('trendTitle', lang),
                              style: const TextStyle(color: AppColors.deepText, fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            Row(
                              children: [
                                Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.income, shape: BoxShape.circle)),
                                const SizedBox(width: 4),
                                Text(lang == 'bn' ? 'আয়' : 'Income', style: const TextStyle(color: AppColors.ink, fontSize: 11)),
                                const SizedBox(width: 10),
                                Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.expense, shape: BoxShape.circle)),
                                const SizedBox(width: 4),
                                Text(lang == 'bn' ? 'খরচ' : 'Expense', style: const TextStyle(color: AppColors.ink, fontSize: 11)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 140,
                          child: BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              minY: 0,
                              maxY: _getMaxY(activeTrends),
                              barTouchData: BarTouchData(
                                enabled: true,
                                touchTooltipData: BarTouchTooltipData(
                                  getTooltipColor: (_) => Colors.white.withOpacity(0.9),
                                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                    if (rod.toY == 0) return null;
                                    final isIncome = rodIndex == 0;
                                    return BarTooltipItem(
                                      UiUtils.formatAmount(rod.toY, lang),
                                      TextStyle(
                                        color: isIncome ? AppColors.income : AppColors.expense,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              titlesData: FlTitlesData(
                                show: true,
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 22,
                                    getTitlesWidget: (value, meta) {
                                      final idx = value.toInt();
                                      if (idx >= 0 && idx < activeTrends.length) {
                                        final rawMonth = (activeTrends[idx]['month'] ?? '').toString();
                                        if (rawMonth.isEmpty) return const SizedBox.shrink();
                                        final translatedMonth = _getMonthLabel(rawMonth, lang);
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 8.0),
                                          child: Text(
                                            translatedMonth,
                                            style: const TextStyle(color: AppColors.muted, fontSize: 10, fontWeight: FontWeight.w600),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              gridData: const FlGridData(show: false),
                              barGroups: List.generate(activeTrends.length, (index) {
                                final trend = activeTrends[index];
                                final rawI = trend['income'] ?? 0;
                                final rawE = trend['expense'] ?? 0;
                                final income = (rawI is num) ? rawI.toDouble() : double.tryParse(rawI.toString()) ?? 0.0;
                                final expense = (rawE is num) ? rawE.toDouble() : double.tryParse(rawE.toString()) ?? 0.0;
                                return BarChartGroupData(
                                  x: index,
                                  barsSpace: 4,
                                  barRods: [
                                    BarChartRodData(
                                      toY: income,
                                      color: AppColors.income,
                                      width: 10,
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                                    ),
                                    BarChartRodData(
                                      toY: expense,
                                      color: AppColors.expense,
                                      width: 10,
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Category Breakdown Card with [Expense | Income] toggle
                  GlassContainer(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppTranslations.t('catTitle', lang),
                              style: const TextStyle(color: AppColors.deepText, fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  _buildFilterPill(
                                    label: lang == 'bn' ? 'খরচ' : 'Expense',
                                    isSelected: effectiveCatFilter == 'expense',
                                    onTap: () {
                                      setState(() {
                                        _userExplicitFilter = true;
                                        _catFilter = 'expense';
                                      });
                                    },
                                  ),
                                  _buildFilterPill(
                                    label: lang == 'bn' ? 'আয়' : 'Income',
                                    isSelected: effectiveCatFilter == 'income',
                                    onTap: () {
                                      setState(() {
                                        _userExplicitFilter = true;
                                        _catFilter = 'income';
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (computedCats.isEmpty) ...[
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                effectiveCatFilter == 'income'
                                    ? (lang == 'bn' ? 'এই মাসে কোনো আয়ের হিসাব নেই' : 'No income transactions for this month')
                                    : (lang == 'bn' ? 'এই মাসে কোনো খরচের হিসাব নেই' : 'No expense transactions for this month'),
                                style: const TextStyle(color: AppColors.ink, fontSize: 13),
                              ),
                            ),
                          ),
                        ] else ...[
                          Builder(
                            builder: (context) {
                              final totalVal = computedCats.fold<double>(0.0, (sum, item) {
                                final rawVal = item['value'] ?? 0;
                                final v = (rawVal is num) ? rawVal.toDouble() : (double.tryParse(rawVal.toString()) ?? 0.0);
                                return sum + v;
                              });

                              return Row(
                                children: [
                                  SizedBox(
                                    width: 110,
                                    height: 110,
                                    child: PieChart(
                                      PieChartData(
                                        sectionsSpace: 2,
                                        centerSpaceRadius: 28,
                                        sections: computedCats.map((cat) {
                                          final rawVal = cat['value'] ?? 0;
                                          final value = (rawVal is num) ? rawVal.toDouble() : double.tryParse(rawVal.toString()) ?? 0.0;
                                          return PieChartSectionData(
                                            color: _getCategoryColor(cat['id'] ?? ''),
                                            value: value <= 0 ? 0.01 : value,
                                            title: '',
                                            radius: 26,
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: computedCats.map<Widget>((cat) {
                                        final id = (cat['id'] ?? '').toString();
                                        final label = _getCategoryLabel(id, lang);
                                        final rawVal = cat['value'] ?? 0;
                                        final val = (rawVal is num) ? rawVal.toDouble() : (double.tryParse(rawVal.toString()) ?? 0.0);
                                        final color = _getCategoryColor(id);
                                        final percent = totalVal > 0 ? (val / totalVal * 100).toStringAsFixed(0) : '0';

                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 6.0),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                                                  const SizedBox(width: 6),
                                                  Text(label, style: const TextStyle(color: AppColors.ink, fontSize: 12)),
                                                  const SizedBox(width: 4),
                                                  Text('($percent%)', style: const TextStyle(color: AppColors.muted, fontSize: 10)),
                                                ],
                                              ),
                                              Text(
                                                UiUtils.formatAmount(val, lang),
                                                style: const TextStyle(color: AppColors.muted, fontSize: 12, fontFamily: 'Space Grotesk'),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  double _getMaxY(List<dynamic> trends) {
    double max = 0;
    for (var t in trends) {
      if (t == null) continue;
      final rawI = t['income'] ?? 0;
      final rawE = t['expense'] ?? 0;
      final i = (rawI is num) ? rawI.toDouble() : double.tryParse(rawI.toString()) ?? 0.0;
      final e = (rawE is num) ? rawE.toDouble() : double.tryParse(rawE.toString()) ?? 0.0;
      if (i > max) max = i;
      if (e > max) max = e;
    }
    return max <= 0 ? 100 : max * 1.25;
  }

  Color _getCategoryColor(String id) {
    switch (id) {
      case 'food': return const Color(0xFFFF6F61);
      case 'rent': return const Color(0xFFD89A4E);
      case 'transport': return const Color(0xFF6FA0E8);
      case 'bills': return const Color(0xFFE8B84B);
      case 'shopping': return const Color(0xFFB27FE8);
      case 'health': return const Color(0xFFE87FB0);
      case 'education': return const Color(0xFF2FBF9F);
      case 'family_support': return const Color(0xFFFB923C);
      case 'tour': return const Color(0xFF6366F1);
      case 'personal': return const Color(0xFF06B6D4);
      case 'loanGiven':
      case 'loan_given': return AppColors.lent;
      case 'loanRepayExpense':
      case 'loan_repay_expense': return AppColors.expense;
      case 'salary': return const Color(0xFF20C997);
      case 'business': return const Color(0xFF0DCAF0);
      case 'tada': return const Color(0xFF38BDF8);
      case 'tuition': return const Color(0xFF10B981);
      case 'other_income':
      case 'otherIncome': return const Color(0xFFFFC107);
      case 'loan_taken':
      case 'loanTaken': return const Color(0xFF198754);
      case 'loan_repay_income':
      case 'loanRepayIncome': return const Color(0xFF0D6EFD);
      default: return const Color(0xFF8B7D93);
    }
  }

  String _getCategoryLabel(String id, String lang) {
    final bnMap = {
      'food': 'খাবার', 'rent': 'বাসাভাড়া', 'transport': 'যাতায়াত', 'bills': 'বিল',
      'shopping': 'কেনাকাটা', 'health': 'স্বাস্থ্য', 'education': 'শিক্ষা', 'family_support': 'বাড়ি / পরিবার', 'tour': 'ভ্রমণ / বাড়ি যাওয়া', 'personal': 'টুকিটাকি / ব্যক্তিগত', 'other': 'অন্যান্য',
      'loanGiven': 'ধার দেওয়া', 'loan_given': 'ধার দেওয়া',
      'loanRepayExpense': 'ধার শোধ করলাম', 'loan_repay_expense': 'ধার শোধ করলাম',
      'salary': 'বেতন', 'business': 'ব্যবসা', 'tada': 'টিএ/ডিএ', 'tuition': 'টিউশন', 'other_income': 'অন্যান্য আয়', 'otherIncome': 'অন্যান্য আয়',
      'loan_taken': 'ধার নেওয়া', 'loanTaken': 'ধার নেওয়া',
      'loan_repay_income': 'ধার ফেরত পেলাম', 'loanRepayIncome': 'ধার ফেরত পেলাম',
    };
    final enMap = {
      'food': 'Food', 'rent': 'Rent', 'transport': 'Transport', 'bills': 'Bills',
      'shopping': 'Shopping', 'health': 'Health', 'education': 'Education', 'family_support': 'Home / Family', 'tour': 'Tour / Travel', 'personal': 'Personal / Pocket', 'other': 'Other',
      'loanGiven': 'Loan given', 'loan_given': 'Loan given',
      'loanRepayExpense': 'Loan repaid by me', 'loan_repay_expense': 'Loan repaid by me',
      'salary': 'Salary', 'business': 'Business', 'tada': 'TA/DA', 'tuition': 'Tuition', 'other_income': 'Other income', 'otherIncome': 'Other income',
      'loan_taken': 'Loan taken', 'loanTaken': 'Loan taken',
      'loan_repay_income': 'Loan repaid to me', 'loanRepayIncome': 'Loan repaid to me',
    };
    return (lang == 'bn' ? bnMap[id] : enMap[id]) ?? id;
  }

  String _getMonthLabel(String rawMonth, String lang) {
    if (rawMonth.isEmpty) return '';
    if (rawMonth.contains('-')) {
      final parts = rawMonth.split('-');
      if (parts.length >= 2) {
        final m = int.tryParse(parts[1]) ?? 1;
        const bnMonths = ['জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে'];
        const enMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        if (m >= 1 && m <= 12) {
          return lang == 'bn' ? bnMonths[m - 1] : enMonths[m - 1];
        }
      }
    }
    final bnMap = {
      'jan': 'জানু', 'feb': 'ফেব্রু', 'mar': 'মার্চ', 'apr': 'এপ্রিল', 'may': 'মে', 'jun': 'জুন',
      'jul': 'জুলাই', 'aug': 'আগস্ট', 'sep': 'সেপ্টে', 'oct': 'অক্টো', 'nov': 'নভে', 'dec': 'ডিসে'
    };
    final enMap = {
      'jan': 'Jan', 'feb': 'Feb', 'mar': 'Mar', 'apr': 'Apr', 'may': 'May', 'jun': 'Jun',
      'jul': 'Jul', 'aug': 'Aug', 'sep': 'Sep', 'oct': 'Oct', 'nov': 'Nov', 'dec': 'Dec'
    };
    final key = rawMonth.length >= 3 ? rawMonth.substring(0, 3).toLowerCase() : rawMonth.toLowerCase();
    return (lang == 'bn' ? bnMap[key] : enMap[key]) ?? rawMonth;
  }
}
