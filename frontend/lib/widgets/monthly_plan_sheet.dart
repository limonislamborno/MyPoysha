import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/constants.dart';
import '../core/translations.dart';
import '../core/ui_utils.dart';
import '../providers/dashboard_provider.dart';
import '../services/api_service.dart';

class MonthlyForecastCodec {
  static const String prefix = '__MONTH_PLAN__:';

  static bool isMonthlyPlan(dynamic plan) {
    final text = plan?['text']?.toString() ?? '';
    return text.startsWith(prefix);
  }

  static Map<String, dynamic>? parse(dynamic plan) {
    final text = plan?['text']?.toString() ?? '';
    if (!text.startsWith(prefix)) return null;
    try {
      final raw = jsonDecode(text.substring(prefix.length));
      if (raw is Map<String, dynamic>) {
        final double income = double.tryParse(raw['income']?.toString() ?? '0') ?? 0.0;
        final String incomeNote = raw['incomeNote']?.toString() ?? '';
        final List<Map<String, dynamic>> expenses = [];
        if (raw['expenses'] is List) {
          for (final item in (raw['expenses'] as List)) {
            if (item is Map) {
              expenses.add({
                'title': item['title']?.toString() ?? '',
                'amount': double.tryParse(item['amount']?.toString() ?? '0') ?? 0.0,
              });
            }
          }
        }
        return {
          'income': income,
          'incomeNote': incomeNote,
          'expenses': expenses,
        };
      }
    } catch (_) {}
    return null;
  }

  static String encode({
    required double income,
    required String incomeNote,
    required List<Map<String, dynamic>> expenses,
  }) {
    return '$prefix${jsonEncode({
      'v': 1,
      'income': income,
      'incomeNote': incomeNote,
      'expenses': expenses,
    })}';
  }

  static String monthKeyFromDate(dynamic rawDate) {
    final dt = DateTime.tryParse(rawDate?.toString() ?? '');
    if (dt == null) return '';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
  }
}

class _ExpenseRowControllers {
  final TextEditingController titleController;
  final TextEditingController amountController;

  _ExpenseRowControllers({String title = '', String amount = ''})
      : titleController = TextEditingController(text: title),
        amountController = TextEditingController(text: amount);

  void dispose() {
    titleController.dispose();
    amountController.dispose();
  }
}

class MonthlyPlanSheet extends ConsumerStatefulWidget {
  final DateTime initialMonth;
  final Map<String, Map<String, dynamic>> existingPlansByMonthKey;

  const MonthlyPlanSheet({
    super.key,
    required this.initialMonth,
    required this.existingPlansByMonthKey,
  });

  @override
  ConsumerState<MonthlyPlanSheet> createState() => _MonthlyPlanSheetState();
}

class _MonthlyPlanSheetState extends ConsumerState<MonthlyPlanSheet> {
  late DateTime _selectedMonth;
  final _incomeController = TextEditingController();
  final _incomeNoteController = TextEditingController();
  final List<_ExpenseRowControllers> _expenseRows = [];
  String? _editingPlanId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateTime(widget.initialMonth.year, widget.initialMonth.month, 1);
    _loadForMonth(_selectedMonth);
  }

  @override
  void dispose() {
    _incomeController.dispose();
    _incomeNoteController.dispose();
    for (final row in _expenseRows) {
      row.dispose();
    }
    super.dispose();
  }

  String _keyFor(DateTime dt) => '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

  void _clearRows() {
    for (final row in _expenseRows) {
      row.dispose();
    }
    _expenseRows.clear();
  }

  void _loadForMonth(DateTime month) {
    _clearRows();
    final key = _keyFor(month);
    final existing = widget.existingPlansByMonthKey[key];
    if (existing != null) {
      _editingPlanId = existing['id']?.toString();
      final parsed = MonthlyForecastCodec.parse(existing);
      if (parsed != null) {
        final inc = parsed['income'] as double? ?? 0.0;
        _incomeController.text = inc > 0
            ? (inc == inc.truncateToDouble() ? inc.toInt().toString() : inc.toString())
            : '';
        _incomeNoteController.text = parsed['incomeNote']?.toString() ?? '';
        final exps = (parsed['expenses'] as List<Map<String, dynamic>>?) ?? [];
        for (final e in exps) {
          final amt = e['amount'] as double? ?? 0.0;
          _expenseRows.add(_ExpenseRowControllers(
            title: e['title']?.toString() ?? '',
            amount: amt > 0
                ? (amt == amt.truncateToDouble() ? amt.toInt().toString() : amt.toString())
                : '',
          ));
        }
      }
    } else {
      _editingPlanId = null;
      _incomeController.clear();
      _incomeNoteController.clear();
    }

    if (_expenseRows.isEmpty) {
      _expenseRows.add(_ExpenseRowControllers());
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
      _loadForMonth(_selectedMonth);
    });
  }

  double get _totalPlannedIncome => double.tryParse(_incomeController.text.trim()) ?? 0.0;

  double get _totalPlannedExpense {
    double sum = 0.0;
    for (final r in _expenseRows) {
      sum += double.tryParse(r.amountController.text.trim()) ?? 0.0;
    }
    return sum;
  }

  Future<void> _submit() async {
    final lang = ref.read(languageProvider);
    final income = _totalPlannedIncome;
    final List<Map<String, dynamic>> expenses = [];
    for (final row in _expenseRows) {
      final title = row.titleController.text.trim();
      final amt = double.tryParse(row.amountController.text.trim()) ?? 0.0;
      if (title.isNotEmpty || amt > 0) {
        expenses.add({
          'title': title.isNotEmpty ? title : (lang == 'bn' ? 'অন্যান্য খরচ' : 'Other expense'),
          'amount': amt,
        });
      }
    }

    if (income <= 0 && expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            lang == 'bn'
                ? 'অনুগ্রহ করে অন্তত সম্ভাব্য আয় বা একটি খরচের তথ্য দিন'
                : 'Please enter expected income or at least one expense item',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final encoded = MonthlyForecastCodec.encode(
        income: income,
        incomeNote: _incomeNoteController.text.trim(),
        expenses: expenses,
      );
      final planDate =
          '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}-01';
      final data = {
        'planDate': planDate,
        'text': encoded,
      };

      final isEdit = _editingPlanId != null && _editingPlanId!.isNotEmpty;
      if (isEdit) {
        await ref.read(apiServiceProvider).updatePlan(_editingPlanId!, data);
      } else {
        await ref.read(apiServiceProvider).createPlan(data);
      }
      ref.invalidate(plansProvider);
      if (mounted) {
        Navigator.pop(context);
        UiUtils.showSuccessPopup(
          context,
          AppTranslations.t(isEdit ? 'updateSuccess' : 'saveSuccess', lang),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppTranslations.t('saveFailed', lang))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final isEdit = _editingPlanId != null;
    final monthLabel = UiUtils.formatMonthYear(_selectedMonth, lang);
    final estBalance = _totalPlannedIncome - _totalPlannedExpense;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            left: 20,
            right: 20,
            top: 20,
          ),
          decoration: const BoxDecoration(
            color: Color.fromRGBO(255, 250, 244, 0.94),
            border: Border(top: BorderSide(color: Colors.white)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit
                                ? (lang == 'bn' ? 'মাসিক পরিকল্পনা সম্পাদনা' : 'Edit Monthly Plan')
                                : (lang == 'bn' ? 'মাসিক আয়-খরচ পরিকল্পনা' : 'Monthly Forecast Plan'),
                            style: const TextStyle(
                              color: AppColors.deepText,
                              fontSize: 18,
                              fontFamily: 'Tiro Bangla',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            lang == 'bn'
                                ? 'আগামী মাসের সম্ভাব্য আয় ও খাতভিত্তিক খরচ সাজান'
                                : 'Estimate upcoming income and planned expenses',
                            style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(LucideIcons.x, color: AppColors.muted, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Month Selector
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5D7C6)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(LucideIcons.chevronLeft, color: AppColors.deepText, size: 18),
                        onPressed: () => _changeMonth(-1),
                      ),
                      Row(
                        children: [
                          const Icon(LucideIcons.calendarDays, color: AppColors.gold, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            monthLabel,
                            style: const TextStyle(
                              color: AppColors.deepText,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.chevronRight, color: AppColors.deepText, size: 18),
                        onPressed: () => _changeMonth(1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Live Preview Summary Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.deepText,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lang == 'bn' ? 'সম্ভাব্য আয়' : 'Est. Income',
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UiUtils.formatAmount(_totalPlannedIncome, lang),
                              style: const TextStyle(
                                color: AppColors.income,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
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
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UiUtils.formatAmount(_totalPlannedExpense, lang),
                              style: const TextStyle(
                                color: AppColors.expense,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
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
                                  ? (lang == 'bn' ? 'সম্ভাব্য সঞ্চয়' : 'Est. Left')
                                  : (lang == 'bn' ? 'সম্ভাব্য ঘাটতি' : 'Deficit'),
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UiUtils.formatAmount(estBalance, lang),
                              style: TextStyle(
                                color: estBalance >= 0 ? AppColors.gold : const Color(0xFFFF8A80),
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Expected Income Input
                Text(
                  lang == 'bn' ? 'সম্ভাব্য আয় (৳)' : 'Expected Income (৳)',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: TextField(
                          controller: _incomeController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(color: AppColors.ink, fontSize: 15, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            hintText: lang == 'bn' ? 'যেমন ৫০০০০' : 'e.g. 50000',
                            hintStyle: const TextStyle(color: Colors.black38, fontSize: 13.5),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: TextField(
                          controller: _incomeNoteController,
                          style: const TextStyle(color: AppColors.ink, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: lang == 'bn' ? 'উৎস (যেমন বেতন)' : 'Source (e.g. Salary)',
                            hintStyle: const TextStyle(color: Colors.black38, fontSize: 12.5),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Cost Breakdown Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      lang == 'bn' ? 'কোথায় কত খরচ হবে' : 'Where money will be spent',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _expenseRows.add(_ExpenseRowControllers());
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.deepText.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.plus, size: 13, color: AppColors.deepText),
                            const SizedBox(width: 4),
                            Text(
                              lang == 'bn' ? 'খাত যোগ' : 'Add item',
                              style: const TextStyle(
                                color: AppColors.deepText,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                ...List.generate(_expenseRows.length, (idx) {
                  final row = _expenseRows[idx];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.black12),
                            ),
                            child: TextField(
                              controller: row.titleController,
                              style: const TextStyle(color: AppColors.ink, fontSize: 13.5),
                              decoration: InputDecoration(
                                hintText: lang == 'bn' ? 'খাত (যেমন বাসাভাড়া)' : 'Item (e.g. Rent)',
                                hintStyle: const TextStyle(color: Colors.black38, fontSize: 12.5),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.black12),
                            ),
                            child: TextField(
                              controller: row.amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                hintText: '৳ 0',
                                hintStyle: TextStyle(color: Colors.black38, fontSize: 13),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(vertical: 11),
                              ),
                            ),
                          ),
                        ),
                        if (_expenseRows.length > 1) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                final removed = _expenseRows.removeAt(idx);
                                removed.dispose();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.expense.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(LucideIcons.trash2, size: 15, color: AppColors.expense),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 18),

                // Submit Button
                GestureDetector(
                  onTap: _isLoading ? null : _submit,
                  child: Container(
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
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Color(0xFF3B1E00), strokeWidth: 2),
                          )
                        : Text(
                            isEdit
                                ? (lang == 'bn' ? 'আপডেট করুন' : 'Update Plan')
                                : AppTranslations.t('savePlan', lang),
                            style: const TextStyle(
                              color: Color(0xFF3B1E00),
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
