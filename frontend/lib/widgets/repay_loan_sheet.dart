import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../services/api_service.dart';
import '../../providers/dashboard_provider.dart';

class RepayLoanSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> loan;

  const RepayLoanSheet({super.key, required this.loan});

  @override
  ConsumerState<RepayLoanSheet> createState() => _RepayLoanSheetState();
}

class _RepayLoanSheetState extends ConsumerState<RepayLoanSheet> {
  final _amountController = TextEditingController();
  bool _isLoading = false;
  DateTime _selectedDate = DateTime.now();

  late double amount;
  late double paid;
  late double due;

  @override
  void initState() {
    super.initState();
    amount = double.tryParse(widget.loan['amount']?.toString() ?? '0') ?? 0;
    paid = double.tryParse(widget.loan['paidAmount']?.toString() ?? '0') ?? 0;
    due = amount - paid;
    _amountController.text = due > 0 ? due.toStringAsFixed(0) : '';
  }

  Future<void> _submit() async {
    if (_amountController.text.isEmpty || due <= 0) return;

    final repayAmount = double.tryParse(_amountController.text) ?? 0;
    if (repayAmount <= 0) return;

    setState(() => _isLoading = true);
    try {
      final data = {
        'amount': repayAmount,
        'paymentDate': _selectedDate.toIso8601String().split('T')[0],
      };
      await ref.read(apiServiceProvider).recordLoanPayment(widget.loan['id'].toString(), data);
      ref.invalidate(dashboardProvider);
      ref.invalidate(loansProvider);
      ref.invalidate(transactionsProvider);
      ref.invalidate(monthlyTrendProvider);
      ref.invalidate(categoryBreakdownProvider);
      if (mounted) {
        Navigator.pop(context);
        UiUtils.showSuccessPopup(context, AppTranslations.t('saveSuccess', ref.read(languageProvider)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppTranslations.t('saveFailed', ref.read(languageProvider)))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final isLent = widget.loan['type'] == 'lent';
    
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            left: 20,
            right: 20,
            top: 20,
          ),
          decoration: const BoxDecoration(
            color: Color.fromRGBO(255, 250, 244, 0.9),
            border: Border(top: BorderSide(color: Colors.white)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(AppTranslations.t('recordPaymentTitle', lang), style: const TextStyle(color: AppColors.deepText, fontSize: 19, fontFamily: 'Tiro Bangla', fontWeight: FontWeight.bold)),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(LucideIcons.x, color: AppColors.muted, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Loan Info Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppTranslations.t('totalAmountLabel', lang), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                          Text(UiUtils.formatAmount(amount, lang), style: const TextStyle(color: AppColors.deepText, fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Divider(color: Colors.white, height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppTranslations.t('paidAmountLabel', lang), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                          Text(UiUtils.formatAmount(paid, lang), style: const TextStyle(color: AppColors.income, fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Divider(color: Colors.white, height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppTranslations.t('dueAmountLabel', lang), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                          Text(UiUtils.formatAmount(due, lang), style: const TextStyle(color: AppColors.expense, fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Transaction Info Text
                Row(
                  children: [
                    Icon(
                      isLent ? LucideIcons.trendingUp : LucideIcons.trendingDown, 
                      color: isLent ? AppColors.income : AppColors.expense, 
                      size: 16
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isLent ? AppTranslations.t('loanTypeLentInfo', lang) : AppTranslations.t('loanTypeBorrowedInfo', lang),
                        style: TextStyle(
                          color: isLent ? AppColors.income : AppColors.expense,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Amount Input
                Text(AppTranslations.t('paymentAmount', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white),
                  ),
                  child: TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.ink, fontSize: 16),
                    decoration: InputDecoration(
                      hintText: AppTranslations.t('amountPh', lang),
                      hintStyle: const TextStyle(color: AppColors.mutedLight, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Date Input
                Text(AppTranslations.t('paymentDate', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: _pickDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(UiUtils.formatDate(_selectedDate, lang), style: const TextStyle(color: AppColors.ink, fontSize: 14)),
                        const Icon(LucideIcons.calendarDays, color: AppColors.ink, size: 14),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Submit Button
                GestureDetector(
                  onTap: (due <= 0 || _isLoading) ? null : _submit,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: due <= 0 
                        ? const LinearGradient(colors: [Colors.grey, Colors.grey])
                        : const LinearGradient(colors: [AppColors.gold, Color(0xFFF0C563)]),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: due <= 0 ? [] : [
                        BoxShadow(color: AppColors.gold.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 6)),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFF3B1E00), strokeWidth: 2))
                        : Text(due <= 0 ? AppTranslations.t('statusPaid', lang) : AppTranslations.t('recordBtn', lang), style: const TextStyle(color: Color(0xFF3B1E00), fontSize: 14, fontWeight: FontWeight.bold)),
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
