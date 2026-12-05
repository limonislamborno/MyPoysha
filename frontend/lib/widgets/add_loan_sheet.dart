import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../services/api_service.dart';
import '../../providers/dashboard_provider.dart';

class AddLoanSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic>? initialLoan;
  final String initialType;

  const AddLoanSheet({super.key, this.initialLoan, this.initialType = 'lent'});

  @override
  ConsumerState<AddLoanSheet> createState() => _AddLoanSheetState();
}

class _AddLoanSheetState extends ConsumerState<AddLoanSheet> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String _type = 'lent';
  bool _affectBalance = true;
  bool _isLoading = false;
  DateTime _selectedDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));

  double get _paidAmount => double.tryParse(widget.initialLoan?['paidAmount']?.toString() ?? '0') ?? 0;
  bool get _hasPayments => widget.initialLoan != null && _paidAmount > 0;

  @override
  void initState() {
    super.initState();
    final loan = widget.initialLoan;
    if (loan != null) {
      _type = loan['type']?.toString() ?? 'lent';
      _affectBalance = loan['affectBalance'] != false;
      _nameController.text = loan['personName']?.toString() ?? '';
      final amt = double.tryParse(loan['amount']?.toString() ?? '');
      if (amt != null) {
        _amountController.text = amt == amt.truncateToDouble() ? amt.toInt().toString() : amt.toString();
      }
      final rawNote = loan['note']?.toString();
      if (rawNote != null && rawNote.trim().isNotEmpty && rawNote.trim().toLowerCase() != 'null') {
        _noteController.text = rawNote.trim();
      }
      final parsedLoanDate = DateTime.tryParse(loan['loanDate']?.toString() ?? '');
      if (parsedLoanDate != null) {
        _selectedDate = parsedLoanDate;
      }
      final parsedDueDate = DateTime.tryParse(loan['dueDate']?.toString() ?? '');
      if (parsedDueDate != null) {
        _dueDate = parsedDueDate;
      } else {
        _dueDate = _selectedDate.add(const Duration(days: 30));
      }
    } else {
      _type = widget.initialType == 'borrowed' ? 'borrowed' : 'lent';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    if (name.isEmpty || amount == null || amount <= 0) return;

    final lang = ref.read(languageProvider);
    if (_hasPayments && amount < _paidAmount) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            lang == 'bn'
                ? 'মোট পরিমাণ ইতোমধ্যে পরিশোধিত টাকার (${UiUtils.formatAmount(_paidAmount, lang)}) চেয়ে কম হতে পারবে না'
                : 'Total amount cannot be less than already paid amount (${UiUtils.formatAmount(_paidAmount, lang)})',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final data = {
        'type': _type,
        'personName': name,
        'amount': amount,
        'note': _noteController.text.trim(),
        'loanDate': _selectedDate.toIso8601String().split('T')[0],
        'dueDate': _dueDate.toIso8601String().split('T')[0],
        'affectBalance': _affectBalance,
      };
      final isEdit = widget.initialLoan != null && widget.initialLoan!['id'] != null;
      if (isEdit) {
        await ref.read(apiServiceProvider).updateLoan(widget.initialLoan!['id'].toString(), data);
      } else {
        await ref.read(apiServiceProvider).createLoan(data);
      }
      ref.invalidate(dashboardProvider);
      ref.invalidate(loansProvider);
      ref.invalidate(transactionsProvider);
      ref.invalidate(monthlyTrendProvider);
      ref.invalidate(categoryBreakdownProvider);
      if (mounted) {
        Navigator.pop(context);
        UiUtils.showSuccessPopup(
          context,
          AppTranslations.t(isEdit ? 'updateSuccess' : 'saveSuccess', ref.read(languageProvider)),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        final msg = e.response?.statusCode == 400
            ? (lang == 'bn'
                ? 'মোট পরিমাণ ইতোমধ্যে পরিশোধিত টাকার চেয়ে কম হতে পারবে না'
                : 'Total amount cannot be less than already paid amount')
            : AppTranslations.t('saveFailed', lang);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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

  Future<void> _pickDate(bool isDueDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isDueDate ? _dueDate : _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isDueDate) {
          _dueDate = picked;
        } else {
          _selectedDate = picked;
          if (_dueDate.isBefore(_selectedDate)) {
            _dueDate = _selectedDate.add(const Duration(days: 30));
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final isEdit = widget.initialLoan != null;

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
                    Text(
                      isEdit ? (lang == 'bn' ? 'ধার-দেনা সম্পাদনা' : 'Edit Loan') : AppTranslations.t('addLoanTitle', lang),
                      style: const TextStyle(color: AppColors.deepText, fontSize: 19, fontFamily: 'Tiro Bangla', fontWeight: FontWeight.bold),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(LucideIcons.x, color: AppColors.muted, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Type Toggle
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _hasPayments ? null : () => setState(() => _type = 'lent'),
                        child: Opacity(
                          opacity: (_hasPayments && _type != 'lent') ? 0.45 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _type == 'lent' ? AppColors.lent : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.black.withOpacity(0.08)),
                            ),
                            alignment: Alignment.center,
                            child: Text(AppTranslations.t('lentTab', lang), style: TextStyle(color: _type == 'lent' ? Colors.white : AppColors.muted, fontSize: 14, fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: _hasPayments ? null : () => setState(() => _type = 'borrowed'),
                        child: Opacity(
                          opacity: (_hasPayments && _type != 'borrowed') ? 0.45 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _type == 'borrowed' ? AppColors.borrow : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.black.withOpacity(0.08)),
                            ),
                            alignment: Alignment.center,
                            child: Text(AppTranslations.t('borrowedTab', lang), style: TextStyle(color: _type == 'borrowed' ? Colors.white : AppColors.muted, fontSize: 14, fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Name
                Text(_type == 'lent' ? AppTranslations.t('lentTo', lang) : AppTranslations.t('borrowedFrom', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white),
                  ),
                  child: TextField(
                    controller: _nameController,
                    style: const TextStyle(color: AppColors.ink, fontSize: 16),
                    decoration: InputDecoration(
                      hintText: AppTranslations.t('namePh', lang),
                      hintStyle: const TextStyle(color: AppColors.mutedLight, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Amount
                Text(AppTranslations.t('amountLabel', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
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
                      hintText: AppTranslations.t('amountPhLoan', lang),
                      hintStyle: const TextStyle(color: AppColors.mutedLight, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Note
                Text(AppTranslations.t('noteLabel', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white),
                  ),
                  child: TextField(
                    controller: _noteController,
                    style: const TextStyle(color: AppColors.ink, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: AppTranslations.t('notePhLoan', lang),
                      hintStyle: const TextStyle(color: AppColors.mutedLight, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Dates
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppTranslations.t('dateLabel', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDate(false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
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
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppTranslations.t('returnDate', lang), style: const TextStyle(fontFamily: 'Hind Siliguri', color: AppColors.muted, fontSize: 12.5)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDate(true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(UiUtils.formatDate(_dueDate, lang), style: const TextStyle(color: AppColors.ink, fontSize: 14)),
                                  const Icon(LucideIcons.calendarDays, color: AppColors.ink, size: 14),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Affect Main Balance Toggle
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _affectBalance
                          ? (_type == 'lent' ? AppColors.lent : AppColors.borrow).withValues(alpha: 0.5)
                          : Colors.black12,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.wallet,
                        size: 18,
                        color: _affectBalance
                            ? (_type == 'lent' ? const Color(0xFFB57D06) : const Color(0xFF047857))
                            : AppColors.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _type == 'lent'
                                  ? (lang == 'bn' ? 'মূল ব্যালেন্স থেকে বিয়োগ হবে' : 'Deduct from Main Balance')
                                  : (lang == 'bn' ? 'মূল ব্যালেন্সে যোগ হবে' : 'Add to Main Balance'),
                              style: const TextStyle(
                                color: AppColors.deepText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _affectBalance
                                  ? (lang == 'bn'
                                      ? 'পকেট ব্যালেন্সে এই টাকা হিসাব হবে'
                                      : 'Updates your main pocket balance')
                                  : (lang == 'bn'
                                      ? 'শুধু ধার-দেনার তালিকায় থাকবে, মূল ব্যালেন্স বদলাবে না'
                                      : 'Tracked in Loans only; main balance unchanged'),
                              style: const TextStyle(color: AppColors.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _affectBalance,
                        activeTrackColor: _type == 'lent' ? AppColors.lent : AppColors.borrow,
                        onChanged: (val) => setState(() => _affectBalance = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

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
                        BoxShadow(color: AppColors.gold.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 6)),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFF3B1E00), strokeWidth: 2))
                        : Text(
                            isEdit ? (lang == 'bn' ? 'আপডেট করুন' : 'Update') : AppTranslations.t('save', lang),
                            style: const TextStyle(color: Color(0xFF3B1E00), fontSize: 14, fontWeight: FontWeight.bold),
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
