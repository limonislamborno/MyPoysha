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
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1);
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

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final trendAsync = ref.watch(monthlyTrendProvider);
    final catAsync = ref.watch(categoryBreakdownProvider(_currentMonthStr));

    final monthLabel = UiUtils.formatMonthYear(_selectedDate, lang);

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
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
            child: Column(
              children: [
                trendAsync.when(
                  data: (trendsRaw) {
                    if (trendsRaw.isEmpty) return const SizedBox.shrink();

                    final trends = List<dynamic>.from(trendsRaw);
                    while (trends.length < 6) {
                      trends.insert(0, {'month': '', 'income': 0, 'expense': 0});
                    }

                    return GlassContainer(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppTranslations.t('trendTitle', lang),
                            style: const TextStyle(color: AppColors.deepText, fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 140,
                            child: BarChart(
                              BarChartData(
                                alignment: BarChartAlignment.spaceAround,
                                maxY: _getMaxY(trends),
                                barTouchData: BarTouchData(
                                  enabled: true,
                                  touchTooltipData: BarTouchTooltipData(
                                    getTooltipColor: (_) => Colors.white.withOpacity(0.8),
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
                                        if (value.toInt() >= 0 && value.toInt() < trends.length) {
                                          final rawMonth = trends[value.toInt()]['month'] ?? '';
                                          if (rawMonth.isEmpty) return const SizedBox.shrink();
                                          final translatedMonth = _getMonthLabel(rawMonth, lang);
                                          return Padding(
                                            padding: const EdgeInsets.only(top: 8.0),
                                            child: Text(
                                              translatedMonth,
                                              style: const TextStyle(color: AppColors.muted, fontSize: 10),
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
                                barGroups: List.generate(trends.length, (index) {
                                  final trend = trends[index];
                                  final rawI = trend['income'] ?? 0;
                                  final rawE = trend['expense'] ?? 0;
                                  final income = (rawI is num) ? rawI.toDouble() : double.tryParse(rawI.toString()) ?? 0.0;
                                  final expense = (rawE is num) ? rawE.toDouble() : double.tryParse(rawE.toString()) ?? 0.0;
                                  return BarChartGroupData(
                                    x: index,
                                    barsSpace: 0,
                                    barRods: [
                                      BarChartRodData(
                                        toY: income,
                                        color: AppColors.income,
                                        width: 12,
                                        borderRadius: BorderRadius.zero,
                                      ),
                                      BarChartRodData(
                                        toY: expense,
                                        color: AppColors.expense,
                                        width: 12,
                                        borderRadius: BorderRadius.zero,
                                      ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
                  error: (err, stack) => GlassContainer(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Center(
                      child: Text(
                        lang == 'bn' ? 'কোনো মাসিক ট্রেন্ড তথ্য নেই' : 'No monthly trend data',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                catAsync.when(
                  data: (cats) {
                    if (cats.isEmpty) {
                      return GlassContainer(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 20,
                        child: Center(
                          child: Text(
                            AppTranslations.t('noTxn', lang),
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      );
                    }
                    return GlassContainer(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppTranslations.t('catTitle', lang),
                            style: const TextStyle(color: AppColors.deepText, fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              SizedBox(
                                width: 110,
                                height: 110,
                                child: PieChart(
                                  PieChartData(
                                    sectionsSpace: 0,
                                    centerSpaceRadius: 28,
                                    sections: List.generate(cats.length, (index) {
                                      final cat = cats[index];
                                      final rawVal = cat['value'] ?? 0;
                                      final value = (rawVal is num) ? rawVal.toDouble() : double.tryParse(rawVal.toString()) ?? 0.0;
                                      return PieChartSectionData(
                                        color: _getCategoryColor(cat['id'] ?? ''),
                                        value: value,
                                        title: '',
                                        radius: 26,
                                      );
                                    }),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: cats.map<Widget>((cat) {
                                    final id = cat['id'] ?? '';
                                    final label = _getCategoryLabel(id, lang);
                                    final val = cat['value'] ?? 0;
                                    final color = _getCategoryColor(id);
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
                          ),
                        ],
                      ),
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
                  error: (err, stack) => GlassContainer(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Center(
                      child: Text(
                        AppTranslations.t('noTxn', lang),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  double _getMaxY(List<dynamic> trends) {
    double max = 0;
    for (var t in trends) {
      final rawI = t['income'] ?? 0;
      final rawE = t['expense'] ?? 0;
      final i = (rawI is num) ? rawI.toDouble() : double.tryParse(rawI.toString()) ?? 0.0;
      final e = (rawE is num) ? rawE.toDouble() : double.tryParse(rawE.toString()) ?? 0.0;
      if (i > max) max = i;
      if (e > max) max = e;
    }
    return max == 0 ? 100 : max * 1.2;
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
      case 'loanGiven': return AppColors.lent;
      case 'loanRepayExpense': return AppColors.expense;
      default: return const Color(0xFF8B7D93);
    }
  }

  String _getCategoryLabel(String id, String lang) {
    final bnMap = {
      'food': 'খাবার', 'rent': 'বাসাভাড়া', 'transport': 'যাতায়াত', 'bills': 'বিল',
      'shopping': 'কেনাকাটা', 'health': 'স্বাস্থ্য', 'education': 'শিক্ষা', 'other': 'অন্যান্য',
      'loanGiven': 'ধার দেওয়া', 'loanRepayExpense': 'ধার শোধ করলাম',
    };
    final enMap = {
      'food': 'Food', 'rent': 'Rent', 'transport': 'Transport', 'bills': 'Bills',
      'shopping': 'Shopping', 'health': 'Health', 'education': 'Education', 'other': 'Other',
      'loanGiven': 'Loan given', 'loanRepayExpense': 'Loan repaid by me',
    };
    return (lang == 'bn' ? bnMap[id] : enMap[id]) ?? id;
  }

  String _getMonthLabel(String rawMonth, String lang) {
    final bnMap = {
      'mar': 'মার্চ', 'apr': 'এপ্রিল', 'may': 'মে', 'jun': 'জুন', 'jul': 'জুলাই', 'aug': 'আগস্ট'
    };
    final enMap = {
      'mar': 'Mar', 'apr': 'Apr', 'may': 'May', 'jun': 'Jun', 'jul': 'Jul', 'aug': 'Aug'
    };
    return (lang == 'bn' ? bnMap[rawMonth.toLowerCase()] : enMap[rawMonth.toLowerCase()]) ?? rawMonth;
  }
}
