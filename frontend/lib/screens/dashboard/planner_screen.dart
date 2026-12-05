import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../providers/dashboard_provider.dart';
import '../../services/api_service.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/add_plan_sheet.dart';
import '../../widgets/monthly_plan_sheet.dart';

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  String _section = 'tasks'; // 'tasks' or 'forecast'

  void _openAddPlan(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddPlanSheet(),
    );
  }

  void _openEditPlan(BuildContext context, Map<String, dynamic> plan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddPlanSheet(initialPlan: plan),
    );
  }

  void _openMonthlyPlan(
    BuildContext context,
    DateTime month,
    Map<String, Map<String, dynamic>> monthPlansMap,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MonthlyPlanSheet(
        initialMonth: month,
        existingPlansByMonthKey: monthPlansMap,
      ),
    );
  }

  Future<void> _deletePlan(
    BuildContext context,
    String planId,
    String subtitle,
    String lang,
  ) async {
    if (planId.isEmpty) return;
    final confirmed = await UiUtils.showConfirmDialog(
      context: context,
      title: lang == 'bn' ? 'পরিকল্পনা মুছুন' : 'Delete Plan',
      message: lang == 'bn'
          ? 'আপনি কি নিশ্চিত যে এই পরিকল্পনাটি মুছে ফেলতে চান?'
          : 'Are you sure you want to delete this plan?',
      subtitle: subtitle,
      icon: LucideIcons.trash2,
      iconColor: const Color(0xFFFF6F61),
      confirmText: AppTranslations.t('confirm', lang),
      cancelText: AppTranslations.t('cancel', lang),
      confirmColor: const Color(0xFFE53935),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiServiceProvider).deletePlan(planId);
      ref.read(apiServiceProvider).markRefreshKey('plans');
      ref.invalidate(plansProvider);
      if (context.mounted) {
        UiUtils.showSuccessPopup(
          context,
          lang == 'bn' ? 'পরিকল্পনা মুছে ফেলা হয়েছে' : 'Plan deleted successfully',
          icon: LucideIcons.trash2,
          color: const Color(0xFFFF6F61),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang == 'bn' ? 'মুছে ফেলতে ব্যর্থ হয়েছে' : 'Failed to delete plan'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(plansProvider);
    final lang = ref.watch(languageProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(
            AppTranslations.t('navPlanner', lang),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontFamily: 'Tiro Bangla',
            ),
          ),
        ),

        // 2-Section Toggle: Task Plan | Next 6 Months
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Row(
            children: [
              Expanded(child: _buildSectionBtn('tasks', AppTranslations.t('taskPlanTab', lang))),
              const SizedBox(width: 8),
              Expanded(child: _buildSectionBtn('forecast', AppTranslations.t('sixMonthPlanTab', lang))),
            ],
          ),
        ),

        Expanded(
          child: plansAsync.when(
            data: (plans) {
              final taskPlans = plans.where((p) => !MonthlyForecastCodec.isMonthlyPlan(p)).toList();
              final Map<String, Map<String, dynamic>> monthPlansMap = {};
              for (final p in plans) {
                if (MonthlyForecastCodec.isMonthlyPlan(p) && p is Map) {
                  final key = MonthlyForecastCodec.monthKeyFromDate(p['planDate']);
                  if (key.isNotEmpty) {
                    monthPlansMap[key] = Map<String, dynamic>.from(p);
                  }
                }
              }

              if (_section == 'tasks') {
                return _buildTaskPlanSection(context, taskPlans, lang);
              }
              return _buildSixMonthForecastSection(context, monthPlansMap, lang);
            },
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
            error: (err, stack) => Center(
              child: Text(
                AppTranslations.t('noPlans', lang),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionBtn(String value, String label) {
    final isActive = _section == value;
    return GestureDetector(
      onTap: () => setState(() => _section = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? AppColors.deepText : Colors.white.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isActive ? AppColors.deepText : Colors.white70),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : AppColors.muted,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskPlanSection(BuildContext context, List<dynamic> taskPlans, String lang) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
      children: [
        // Action Card
        GestureDetector(
          onTap: () => _openAddPlan(context),
          child: GlassContainer(
            padding: const EdgeInsets.all(16),
            borderRadius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.notebookPen, color: AppColors.deepText, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          AppTranslations.t('plannerTitle', lang),
                          style: const TextStyle(
                            color: AppColors.deepText,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const Icon(LucideIcons.circlePlus, color: AppColors.gold, size: 20),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  AppTranslations.t('plannerSub', lang),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.gold, Color(0xFFF0C563)]),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(color: AppColors.gold.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 6)),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    AppTranslations.t('savePlan', lang),
                    style: const TextStyle(
                      color: Color(0xFF3B1E00),
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),
        Text(
          AppTranslations.t('yourPlans', lang),
          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),

        if (taskPlans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                AppTranslations.t('noPlans', lang),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          )
        else
          ...taskPlans.map((plan) {
            final planId = plan['id']?.toString() ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => _openEditPlan(context, Map<String, dynamic>.from(plan)),
                child: GlassContainer(
                  padding: const EdgeInsets.all(14),
                  borderRadius: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            UiUtils.formatDate(plan['planDate'] ?? '', lang, format: 'MMM d, yyyy'),
                            style: const TextStyle(
                              color: AppColors.deepText,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () => _openEditPlan(context, Map<String, dynamic>.from(plan)),
                                child: const Padding(
                                  padding: EdgeInsets.all(4.0),
                                  child: Icon(LucideIcons.pencil, color: AppColors.deepText, size: 15),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => _deletePlan(context, planId, plan['text']?.toString() ?? '', lang),
                                child: const Padding(
                                  padding: EdgeInsets.all(4.0),
                                  child: Icon(LucideIcons.trash2, color: AppColors.muted, size: 15),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        plan['text'] ?? '',
                        style: const TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildSixMonthForecastSection(
    BuildContext context,
    Map<String, Map<String, dynamic>> monthPlansMap,
    String lang,
  ) {
    final now = DateTime.now();
    final List<DateTime> upcomingMonths = List.generate(
      6,
      (i) => DateTime(now.year, now.month + 1 + i, 1),
    );
    final Set<String> upcomingKeys = upcomingMonths
        .map((m) => '${m.year}-${m.month.toString().padLeft(2, '0')}')
        .toSet();

    // Include any additional saved monthly forecast months outside the upcoming 6 months
    final List<DateTime> extraMonths = [];
    for (final key in monthPlansMap.keys) {
      if (!upcomingKeys.contains(key)) {
        final parts = key.split('-');
        if (parts.length == 2) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          if (y != null && m != null) {
            extraMonths.add(DateTime(y, m, 1));
          }
        }
      }
    }
    extraMonths.sort((a, b) => a.compareTo(b));

    double total6MonthIncome = 0;
    double total6MonthExpense = 0;
    int plannedCount = 0;
    for (final m in upcomingMonths) {
      final key = '${m.year}-${m.month.toString().padLeft(2, '0')}';
      final plan = monthPlansMap[key];
      if (plan != null) {
        final parsed = MonthlyForecastCodec.parse(plan);
        if (parsed != null) {
          plannedCount++;
          total6MonthIncome += parsed['income'] as double? ?? 0.0;
          final exps = (parsed['expenses'] as List<Map<String, dynamic>>?) ?? [];
          for (final e in exps) {
            total6MonthExpense += e['amount'] as double? ?? 0.0;
          }
        }
      }
    }
    final net6MonthSavings = total6MonthIncome - total6MonthExpense;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
      children: [
        // 6-Month Overview Banner
        GlassContainer(
          isDark: true,
          padding: const EdgeInsets.all(16),
          borderRadius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.calendarRange, color: AppColors.gold, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        lang == 'bn' ? 'পরবর্তী ৬ মাসের পূর্বাভাস' : 'Next 6 Months Forecast',
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Text(
                    lang == 'bn'
                        ? '${UiUtils.toBangla(plannedCount.toString(), 'bn')}/৬ মাস সেট'
                        : '$plannedCount/6 planned',
                    style: const TextStyle(color: AppColors.gold, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lang == 'bn' ? 'সম্ভাব্য আয়' : 'Est. Income',
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          UiUtils.formatAmount(total6MonthIncome, lang),
                          style: const TextStyle(color: AppColors.income, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          lang == 'bn' ? 'সম্ভাব্য খরচ' : 'Planned Cost',
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          UiUtils.formatAmount(total6MonthExpense, lang),
                          style: const TextStyle(color: AppColors.expense, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          net6MonthSavings >= 0
                              ? (lang == 'bn' ? 'সম্ভাব্য সঞ্চয়' : 'Est. Savings')
                              : (lang == 'bn' ? 'সম্ভাব্য ঘাটতি' : 'Est. Deficit'),
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          UiUtils.formatAmount(net6MonthSavings, lang),
                          style: TextStyle(
                            color: net6MonthSavings >= 0 ? AppColors.gold : const Color(0xFFFF8A80),
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        ...upcomingMonths.map((month) => _buildMonthForecastCard(context, month, monthPlansMap, lang)),

        if (extraMonths.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            lang == 'bn' ? 'অন্যান্য মাসের পরিকল্পনা' : 'Other Planned Months',
            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          ...extraMonths.map((month) => _buildMonthForecastCard(context, month, monthPlansMap, lang)),
        ],
      ],
    );
  }

  Widget _buildMonthForecastCard(
    BuildContext context,
    DateTime month,
    Map<String, Map<String, dynamic>> monthPlansMap,
    String lang,
  ) {
    final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final rawPlan = monthPlansMap[key];
    final parsed = rawPlan != null ? MonthlyForecastCodec.parse(rawPlan) : null;
    final monthTitle = UiUtils.formatMonthYear(month, lang);

    if (parsed == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: () => _openMonthlyPlan(context, month, monthPlansMap),
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            borderRadius: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      monthTitle,
                      style: const TextStyle(
                        color: AppColors.deepText,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lang == 'bn'
                          ? 'আয় ও খরচ সেট করতে ট্যাপ করুন'
                          : 'Tap to plan expected income & costs',
                      style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.deepText.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.deepText.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.plus, size: 13, color: AppColors.deepText),
                      const SizedBox(width: 4),
                      Text(
                        lang == 'bn' ? 'সেট করুন' : 'Plan',
                        style: const TextStyle(
                          color: AppColors.deepText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final income = parsed['income'] as double? ?? 0.0;
    final incomes = (parsed['incomes'] as List<Map<String, dynamic>>?) ?? [];
    final expenses = (parsed['expenses'] as List<Map<String, dynamic>>?) ?? [];
    final totalExpense = expenses.fold<double>(0.0, (sum, e) => sum + (e['amount'] as double? ?? 0.0));
    final estBalance = income - totalExpense;
    final planId = rawPlan!['id']?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => _openMonthlyPlan(context, month, monthPlansMap),
        child: GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          borderRadius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      monthTitle,
                      style: const TextStyle(
                        color: AppColors.deepText,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openMonthlyPlan(context, month, monthPlansMap),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.deepText.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(LucideIcons.pencil, color: AppColors.deepText, size: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _deletePlan(context, planId, monthTitle, lang),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.expense.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(LucideIcons.trash2, color: Color(0xFFB91C1C), size: 14),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lang == 'bn' ? 'সম্ভাব্য আয়' : 'Income',
                          style: const TextStyle(color: AppColors.muted, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          UiUtils.formatAmount(income, lang),
                          style: const TextStyle(color: Color(0xFF047857), fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          lang == 'bn' ? 'পরিকল্পিত খরচ' : 'Planned Cost',
                          style: const TextStyle(color: AppColors.muted, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          UiUtils.formatAmount(totalExpense, lang),
                          style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          estBalance >= 0
                              ? (lang == 'bn' ? 'অবশিষ্ট' : 'Est. Left')
                              : (lang == 'bn' ? 'ঘাটতি' : 'Deficit'),
                          style: const TextStyle(color: AppColors.muted, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          UiUtils.formatAmount(estBalance, lang),
                          style: TextStyle(
                            color: estBalance >= 0 ? AppColors.deepText : const Color(0xFFB91C1C),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (incomes.isNotEmpty || expenses.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Divider(color: Colors.black12, height: 1),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...incomes.map((incItem) {
                      final title = incItem['title']?.toString() ?? '';
                      final amt = incItem['amount'] as double? ?? 0.0;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F7F0),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          '+ $title: ${UiUtils.formatAmount(amt, lang)}',
                          style: const TextStyle(
                            color: Color(0xFF047857),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }),
                    ...expenses.map((e) {
                      final title = e['title']?.toString() ?? '';
                      final amt = e['amount'] as double? ?? 0.0;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Text(
                          '- $title: ${UiUtils.formatAmount(amt, lang)}',
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
