import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../providers/dashboard_provider.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';

import '../../widgets/add_loan_sheet.dart';
import '../../widgets/repay_loan_sheet.dart';

class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});

  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  String _searchQuery = '';
  String get _loanTab => ref.read(loanTabProvider);

  @override
  Widget build(BuildContext context) {
    final loansAsync = ref.watch(loansProvider);
    final lang = ref.watch(languageProvider);
    ref.watch(loanTabProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(AppTranslations.t('navLoans', lang), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'Tiro Bangla')),
        ),
        
        // Search & Filter
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: GlassContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  borderRadius: 12,
                  child: Row(
                    children: [
                      const Icon(LucideIcons.search, color: Colors.white60, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: AppTranslations.t('searchLoan', lang),
                            hintStyle: const TextStyle(color: Colors.white54),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onChanged: (val) => setState(() => _searchQuery = val),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const GlassContainer(
                padding: EdgeInsets.all(12),
                borderRadius: 12,
                child: Icon(LucideIcons.slidersHorizontal, color: Colors.white70, size: 16),
              ),
            ],
          ),
        ),

        // Tab Toggle
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Expanded(child: _buildTabBtn('lent', AppTranslations.t('lentTab', lang))),
              const SizedBox(width: 8),
              Expanded(child: _buildTabBtn('borrowed', AppTranslations.t('borrowedTab', lang))),
            ],
          ),
        ),

        Expanded(
          child: loansAsync.when(
            data: (loans) {
              double totalAmount = 0;
              double dueAmount = 0;

              for (var loan in loans) {
                if (loan['type'] == _loanTab) {
                  totalAmount += double.tryParse(loan['amount']?.toString() ?? '0') ?? 0;
                  dueAmount += (double.tryParse(loan['amount']?.toString() ?? '0') ?? 0) - (double.tryParse(loan['paidAmount']?.toString() ?? '0') ?? 0);
                }
              }

              final filteredLoans = loans.where((loan) {
                if (loan['type'] != _loanTab) return false;
                if (_searchQuery.isNotEmpty) {
                  final q = _searchQuery.toLowerCase();
                  final person = (loan['personName'] ?? '').toLowerCase();
                  if (!person.contains(q)) return false;
                }
                return true;
              }).toList();

              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8).copyWith(bottom: 120),
                children: [
                  // Banner
                  GlassContainer(
                    isDark: true,
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.circleDollarSign, color: _loanTab == 'lent' ? AppColors.gold : AppColors.borrow, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              _loanTab == 'lent' ? AppTranslations.t('totalLentBanner', lang) : AppTranslations.t('totalBorrowedBanner', lang),
                              style: const TextStyle(fontSize: 12.5, color: Colors.white70, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          UiUtils.formatAmount(totalAmount, lang),
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${UiUtils.formatAmount(dueAmount, lang)} ${AppTranslations.t('stillDue', lang)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: dueAmount > 0 ? const Color(0xFFFF8A80) : const Color(0xFF69F0AE),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (filteredLoans.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: Text(AppTranslations.t('noLoan', lang), style: const TextStyle(color: Colors.white70, fontSize: 13))),
                    )
                  else
                    ...filteredLoans.map((loan) {
                      final amount = double.tryParse(loan['amount']?.toString() ?? '0') ?? 0;
                      final paid = double.tryParse(loan['paidAmount']?.toString() ?? '0') ?? 0;
                      final due = amount - paid;
                      final pct = amount > 0 ? (paid / amount) : 0.0;
                      final person = loan['personName']?.toString() ?? '';
                      final dueDate = loan['dueDate']?.toString() ?? '';
                      final isFullyPaid = due <= 0;
                      final affectBalance = loan['affectBalance'] != false;
                      final progressClamped = pct.clamp(0.0, 1.0);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GestureDetector(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (context) => RepayLoanSheet(loan: loan),
                            );
                          },
                          child: GlassContainer(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            borderRadius: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              color: _loanTab == 'lent'
                                                  ? AppColors.lent.withOpacity(0.2)
                                                  : AppColors.borrow.withOpacity(0.2),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              _loanTab == 'lent' ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft,
                                              color: _loanTab == 'lent' ? const Color(0xFFB57D06) : const Color(0xFF047857),
                                              size: 16,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  person,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors.deepText,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15.5,
                                                  ),
                                                ),
                                                if (!affectBalance)
                                                  Text(
                                                    lang == 'bn' ? 'মূল ব্যালেন্সের বাইরে' : 'Outside main balance',
                                                    style: const TextStyle(
                                                      color: Color(0xFF6B5C78),
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        GestureDetector(
                                          onTap: () {
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              backgroundColor: Colors.transparent,
                                              builder: (context) => AddLoanSheet(initialLoan: loan),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: AppColors.deepText.withValues(alpha: 0.1),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: AppColors.deepText.withValues(alpha: 0.2),
                                              ),
                                            ),
                                            child: const Icon(
                                              LucideIcons.pencil,
                                              size: 13,
                                              color: AppColors.deepText,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: isFullyPaid ? const Color(0xFFE6F7F0) : const Color(0xFFFFECEB),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(
                                              color: isFullyPaid ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                              width: 1.2,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                isFullyPaid ? LucideIcons.checkCheck : LucideIcons.clock,
                                                size: 13,
                                                color: isFullyPaid ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                isFullyPaid ? AppTranslations.t('paidBadge', lang) : AppTranslations.t('dueBadge', lang),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isFullyPaid ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppTranslations.t('totalAmountLabel', lang),
                                          style: const TextStyle(
                                            color: Color(0xFF5D4A6D),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          UiUtils.formatAmount(amount, lang),
                                          style: const TextStyle(
                                            color: AppColors.deepText,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          AppTranslations.t('dueAmountLabel', lang),
                                          style: TextStyle(
                                            color: isFullyPaid ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          UiUtils.formatAmount(isFullyPaid ? 0 : due, lang),
                                          style: TextStyle(
                                            color: isFullyPaid ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDED0E6),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      if (progressClamped > 0)
                                        Expanded(
                                          flex: (progressClamped * 100).toInt(),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: isFullyPaid
                                                  ? const Color(0xFF10B981)
                                                  : (_loanTab == 'lent' ? const Color(0xFFD97706) : const Color(0xFF059669)),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      if (progressClamped < 1.0)
                                        Expanded(
                                          flex: ((1.0 - progressClamped) * 100).toInt(),
                                          child: const SizedBox(),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(LucideIcons.circleCheck, size: 13, color: Color(0xFF4A3859)),
                                        const SizedBox(width: 5),
                                        Text(
                                          '${AppTranslations.t('paidSoFar', lang)}: ${UiUtils.formatAmount(paid, lang)}',
                                          style: const TextStyle(
                                            color: AppColors.deepText,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (dueDate.isNotEmpty)
                                      Row(
                                        children: [
                                          Icon(
                                            LucideIcons.calendarClock,
                                            size: 13,
                                            color: !isFullyPaid ? const Color(0xFFB91C1C) : const Color(0xFF4A3859),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            '${AppTranslations.t('dueDateLabel', lang)}: ${UiUtils.formatDate(dueDate, lang, format: "dd MMM yyyy")}',
                                            style: TextStyle(
                                              color: !isFullyPaid ? const Color(0xFFB91C1C) : AppColors.deepText,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
            error: (err, stack) => Center(
              child: Text(
                AppTranslations.t('noLoans', lang),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabBtn(String value, String label) {
    final isActive = _loanTab == value;
    return GestureDetector(
      onTap: () => ref.read(loanTabProvider.notifier).state = value,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? AppColors.deepText : Colors.white.withOpacity(0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isActive ? AppColors.deepText : Colors.white70),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : AppColors.muted,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
