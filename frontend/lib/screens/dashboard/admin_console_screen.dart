import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';
import '../../services/api_service.dart';
import '../../providers/dashboard_provider.dart';

class AdminConsoleScreen extends ConsumerStatefulWidget {
  const AdminConsoleScreen({super.key});

  @override
  ConsumerState<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends ConsumerState<AdminConsoleScreen> {
  String _searchQuery = '';
  final Set<String> _loadingUserIds = {};

  Future<void> _toggleStatus(String userId, String email, bool currentStatus) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _loadingUserIds.add(userId);
    });

    try {
      await ref.read(apiServiceProvider).toggleAdminUserStatus(userId);
      ref.invalidate(adminUsersProvider);
      if (mounted) {
        final lang = ref.read(languageProvider);
        UiUtils.showSuccessPopup(
          context,
          AppTranslations.t('statusUpdated', lang),
          icon: LucideIcons.userCheck,
          color: const Color(0xFF4CAF50),
        );
      }
    } catch (e) {
      if (mounted) {
        final lang = ref.read(languageProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang == 'bn' ? 'স্ট্যাটাস আপডেট করতে ব্যর্থ হয়েছে' : 'Failed to update user status'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingUserIds.remove(userId);
        });
      }
    }
  }

  Future<void> _confirmDeleteUserData(String userId, String email) async {
    final lang = ref.read(languageProvider);
    bool isSpecificMonth = true;
    DateTime selectedMonth = DateTime.now();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final monthStr = '${selectedMonth.year}-${selectedMonth.month.toString().padLeft(2, '0')}';
            final monthLabel = UiUtils.formatMonthYear(selectedMonth, lang);

            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                    left: 20,
                    right: 20,
                    top: 20,
                  ),
                  decoration: const BoxDecoration(
                    color: Color.fromRGBO(255, 250, 244, 0.96),
                    border: Border(top: BorderSide(color: Colors.white, width: 1.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC48E1A).withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(LucideIcons.rotateCcw, color: Color(0xFFC48E1A), size: 18),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lang == 'bn' ? 'ইউজার ডেটা রিসেট' : 'Reset User Data',
                                    style: const TextStyle(
                                      color: AppColors.deepText,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Tiro Bangla',
                                    ),
                                  ),
                                  Text(
                                    email,
                                    style: const TextStyle(color: AppColors.muted, fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.x, color: AppColors.muted, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Option 1: Specific Month
                      GestureDetector(
                        onTap: () {
                          setModalState(() {
                            isSpecificMonth = true;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSpecificMonth ? Colors.white : Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSpecificMonth ? AppColors.gold : Colors.white,
                              width: isSpecificMonth ? 1.8 : 1,
                            ),
                            boxShadow: isSpecificMonth
                                ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 3))]
                                : [],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isSpecificMonth ? LucideIcons.circleCheck : LucideIcons.circle,
                                    color: isSpecificMonth ? AppColors.gold : AppColors.muted,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      lang == 'bn' ? 'নির্দিষ্ট একটি মাসের ডেটা রিসেট' : 'Reset Specific Month',
                                      style: TextStyle(
                                        color: AppColors.deepText,
                                        fontSize: 14,
                                        fontWeight: isSpecificMonth ? FontWeight.bold : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: Text(
                                  lang == 'bn'
                                      ? 'শুধুমাত্র নির্বাচিত মাসের লেনদেন, ধার-দেনা ও প্ল্যান মুছে যাবে।'
                                      : 'Only transactions, loans, and plans for the selected month will be erased.',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                                ),
                              ),
                              if (isSpecificMonth) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5EFE6),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFFE2D6C5)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        icon: const Icon(LucideIcons.chevronLeft, color: AppColors.deepText, size: 18),
                                        onPressed: () {
                                          setModalState(() {
                                            selectedMonth = DateTime(selectedMonth.year, selectedMonth.month - 1);
                                          });
                                        },
                                      ),
                                      Row(
                                        children: [
                                          const Icon(LucideIcons.calendarDays, color: Color(0xFFC48E1A), size: 15),
                                          const SizedBox(width: 8),
                                          Text(
                                            monthLabel,
                                            style: const TextStyle(
                                              color: AppColors.deepText,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      IconButton(
                                        icon: const Icon(LucideIcons.chevronRight, color: AppColors.deepText, size: 18),
                                        onPressed: () {
                                          setModalState(() {
                                            selectedMonth = DateTime(selectedMonth.year, selectedMonth.month + 1);
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Option 2: All Data (All Time)
                      GestureDetector(
                        onTap: () {
                          setModalState(() {
                            isSpecificMonth = false;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: !isSpecificMonth ? Colors.white : Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: !isSpecificMonth ? const Color(0xFFE53935) : Colors.white,
                              width: !isSpecificMonth ? 1.8 : 1,
                            ),
                            boxShadow: !isSpecificMonth
                                ? [BoxShadow(color: const Color(0xFFE53935).withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 3))]
                                : [],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    !isSpecificMonth ? LucideIcons.circleCheck : LucideIcons.circle,
                                    color: !isSpecificMonth ? const Color(0xFFE53935) : AppColors.muted,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      lang == 'bn' ? 'সকল ডেটা সম্পূর্ণ মুছে ফেলুন (শুরু থেকে সব)' : 'Reset All Data (All Time)',
                                      style: TextStyle(
                                        color: !isSpecificMonth ? const Color(0xFFD32F2F) : AppColors.deepText,
                                        fontSize: 14,
                                        fontWeight: !isSpecificMonth ? FontWeight.bold : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: Text(
                                  lang == 'bn'
                                      ? 'এই ইউজারের শুরু থেকে আজকের সমস্ত লেনদেন, ধার-দেনা ও প্ল্যান সম্পূর্ণ মুছে যাবে।'
                                      : 'All financial transactions, loans, and plans from the very beginning will be permanently deleted.',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => Navigator.pop(ctx),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.black12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  AppTranslations.t('cancel', lang),
                                  style: const TextStyle(color: AppColors.deepText, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pop(ctx, {
                                  'isSpecificMonth': isSpecificMonth,
                                  'month': monthStr,
                                  'monthLabel': monthLabel,
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isSpecificMonth
                                        ? [const Color(0xFFE5A020), const Color(0xFFC48E1A)]
                                        : [const Color(0xFFE53935), const Color(0xFFC62828)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (isSpecificMonth ? const Color(0xFFE5A020) : const Color(0xFFE53935)).withValues(alpha: 0.35),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  isSpecificMonth
                                      ? (lang == 'bn' ? '$monthLabel মুছুন' : 'Reset $monthLabel')
                                      : (lang == 'bn' ? 'সব ডেটা মুছুন' : 'Reset Everything'),
                                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      final isMonth = result['isSpecificMonth'] == true;
      final month = isMonth ? (result['month'] as String) : null;
      final label = result['monthLabel'] as String? ?? '';

      HapticFeedback.heavyImpact();
      setState(() {
        _loadingUserIds.add(userId);
      });
      try {
        await ref.read(apiServiceProvider).deleteAdminUserData(userId, month: month);
        ref.invalidate(adminUsersProvider);
        ref.invalidate(dashboardProvider);
        ref.invalidate(transactionsProvider);
        ref.invalidate(loansProvider);
        ref.invalidate(plansProvider);
        ref.invalidate(monthlyTrendProvider);
        ref.invalidate(categoryBreakdownProvider);
        if (mounted) {
          UiUtils.showSuccessPopup(
            context,
            isMonth
                ? (lang == 'bn' ? '$label মাসের ডেটা সফলভাবে রিসেট হয়েছে' : 'Data reset successfully for $label')
                : (lang == 'bn' ? 'সমস্ত ডেটা সফলভাবে মুছে ফেলা হয়েছে' : 'All user data reset successfully'),
            icon: LucideIcons.rotateCcw,
            color: const Color(0xFFFFB26B),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(lang == 'bn' ? 'ডেটা রিসেট করতে ব্যর্থ হয়েছে: $e' : 'Failed to reset user data: $e'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _loadingUserIds.remove(userId);
          });
        }
      }
    }
  }

  Future<void> _confirmDeleteUser(String userId, String email) async {
    final lang = ref.read(languageProvider);
    final confirmed = await UiUtils.showConfirmDialog(
      context: context,
      title: AppTranslations.t('deleteUser', lang),
      message: AppTranslations.t('deleteUserConfirm', lang),
      subtitle: email,
      icon: LucideIcons.userMinus,
      iconColor: const Color(0xFFFF5252),
      confirmText: AppTranslations.t('confirm', lang),
      cancelText: AppTranslations.t('cancel', lang),
      confirmColor: const Color(0xFFD32F2F),
    );

    if (confirmed == true) {
      HapticFeedback.heavyImpact();
      setState(() {
        _loadingUserIds.add(userId);
      });
      try {
        await ref.read(apiServiceProvider).deleteAdminUser(userId);
        ref.invalidate(adminUsersProvider);
        ref.invalidate(dashboardProvider);
        ref.invalidate(transactionsProvider);
        ref.invalidate(loansProvider);
        ref.invalidate(plansProvider);
        ref.invalidate(monthlyTrendProvider);
        ref.invalidate(categoryBreakdownProvider);
        if (mounted) {
          UiUtils.showSuccessPopup(
            context,
            AppTranslations.t('deleteUserSuccess', lang),
            icon: LucideIcons.trash2,
            color: const Color(0xFFD32F2F),
          );
        }
      } catch (e) {
        if (mounted) {
          final lang = ref.read(languageProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(lang == 'bn' ? 'ডেটা রিসেট করতে ব্যর্থ হয়েছে' : 'Failed to reset user data'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _loadingUserIds.remove(userId);
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final usersAsync = ref.watch(adminUsersProvider);

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              const Icon(LucideIcons.shieldCheck, color: AppColors.gold, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppTranslations.t('adminConsole', lang),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'Tiro Bangla',
                      ),
                    ),
                    const Text(
                      'limonislamborno@gmail.com',
                      style: TextStyle(color: Color(0xFFD6C3E8), fontSize: 11),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.refreshCw, color: Colors.white70, size: 20),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ref.invalidate(adminUsersProvider);
                },
              ),
            ],
          ),
        ),

              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: GlassContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  borderRadius: 14,
                  child: Row(
                    children: [
                      const Icon(LucideIcons.search, color: AppColors.muted, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          style: const TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            hintText: AppTranslations.t('searchUser', lang),
                            hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
                            border: InputBorder.none,
                          ),
                          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(() => _searchQuery = ''),
                          child: const Icon(LucideIcons.x, color: AppColors.muted, size: 16),
                        ),
                    ],
                  ),
                ),
              ),

              // User List
              Expanded(
                child: usersAsync.when(
                  data: (users) {
                    final filteredUsers = users.where((u) {
                      final email = (u['email'] ?? '').toString().toLowerCase();
                      final displayName = (u['displayName'] ?? '').toString().toLowerCase();
                      if (_searchQuery.isEmpty) return true;
                      return email.contains(_searchQuery) || displayName.contains(_searchQuery);
                    }).toList();

                    final totalCount = users.length;
                    final activeCount = users.where((u) => u['active'] == true).length;
                    final inactiveCount = totalCount - activeCount;

                    return RefreshIndicator(
                      color: AppColors.gold,
                      backgroundColor: const Color(0xFF2A1240),
                      onRefresh: () async => ref.refresh(adminUsersProvider.future),
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8).copyWith(bottom: 120),
                        children: [
                          // KPI Row
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                _buildKpiCard(
                                  AppTranslations.t('allUsers', lang),
                                  UiUtils.toBangla(totalCount.toString(), lang),
                                  AppColors.ink,
                                ),
                                const SizedBox(width: 8),
                                _buildKpiCard(
                                  AppTranslations.t('activeStatus', lang),
                                  UiUtils.toBangla(activeCount.toString(), lang),
                                  const Color(0xFF1B8062),
                                ),
                                const SizedBox(width: 8),
                                _buildKpiCard(
                                  AppTranslations.t('inactiveStatus', lang),
                                  UiUtils.toBangla(inactiveCount.toString(), lang),
                                  const Color(0xFFD32F2F),
                                ),
                              ],
                            ),
                          ),

                          if (filteredUsers.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 60),
                                child: Text(
                                  AppTranslations.t('noUsersFound', lang),
                                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                                ),
                              ),
                            )
                          else
                            ...filteredUsers.map((u) => _buildUserCard(u, lang)),
                          const SizedBox(height: 40),
                        ],
                      ),
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.gold),
                  ),
                  error: (err, stack) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(LucideIcons.triangleAlert, color: Color(0xFFFF6B6B), size: 40),
                          const SizedBox(height: 12),
                          Text(
                            lang == 'bn' ? 'ব্যবহারকারীদের তথ্য লোড করা যায়নি' : 'Unable to load users',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: const Color(0xFF2A1240),
                            ),
                            icon: const Icon(LucideIcons.refreshCw, size: 16),
                            label: const Text('Retry'),
                            onPressed: () => ref.invalidate(adminUsersProvider),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
  }

  Widget _buildKpiCard(String title, String count, Color countColor) {
    return Expanded(
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        borderRadius: 14,
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                color: countColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.deepText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user, String lang) {
    final userId = user['userId']?.toString() ?? '';
    final email = user['email']?.toString() ?? 'No email';
    final displayName = user['displayName']?.toString() ?? '';
    final isActive = user['active'] == true;
    final txnCount = user['transactionCount'] ?? 0;
    final loanCount = user['loanCount'] ?? 0;
    final createdAt = user['createdAt'];
    final isAdmin = email.trim().toLowerCase() == 'limonislamborno@gmail.com';
    final isLoading = _loadingUserIds.contains(userId);

    String formattedDate = '';
    if (createdAt != null) {
      formattedDate = UiUtils.formatDate(createdAt, lang, format: 'dd MMM yyyy');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        borderRadius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Avatar, User Details, and Compact Switch
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: isAdmin
                      ? AppColors.gold.withValues(alpha: 0.25)
                      : (isActive ? const Color(0x262FBF9F) : const Color(0x26FF6F61)),
                  child: Icon(
                    isAdmin ? LucideIcons.shieldCheck : LucideIcons.user,
                    color: isAdmin ? const Color(0xFF8B5E00) : (isActive ? AppColors.income : AppColors.expense),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              displayName.isNotEmpty ? displayName : email.split('@')[0],
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isAdmin) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.25),
                                border: Border.all(color: const Color(0xFFC48E1A), width: 1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                AppTranslations.t('adminBadge', lang),
                                style: const TextStyle(
                                  color: Color(0xFF8B5E00),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        email,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Compact Active / Inactive Toggle Switch
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isActive ? const Color(0xFF1B8062) : const Color(0xFFD32F2F),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isActive
                          ? AppTranslations.t('activeStatus', lang)
                          : AppTranslations.t('inactiveStatus', lang),
                      style: TextStyle(
                        color: isActive ? const Color(0xFF1B8062) : const Color(0xFFD32F2F),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Transform.scale(
                      scale: 0.68,
                      child: Switch(
                        value: isActive,
                        activeThumbColor: AppColors.income,
                        activeTrackColor: AppColors.income.withValues(alpha: 0.35),
                        inactiveThumbColor: AppColors.expense,
                        inactiveTrackColor: AppColors.expense.withValues(alpha: 0.25),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: isLoading
                            ? null
                            : (val) => _toggleStatus(userId, email, isActive),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Row 2: Inline Stats & Compact Action Buttons
            Row(
              children: [
                // Quick stats
                const Icon(LucideIcons.arrowLeftRight, size: 11, color: AppColors.muted),
                const SizedBox(width: 3),
                Text(
                  UiUtils.toBangla(txnCount.toString(), lang),
                  style: const TextStyle(color: AppColors.deepText, fontSize: 11, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                const Icon(LucideIcons.handCoins, size: 11, color: AppColors.muted),
                const SizedBox(width: 3),
                Text(
                  UiUtils.toBangla(loanCount.toString(), lang),
                  style: const TextStyle(color: AppColors.deepText, fontSize: 11, fontWeight: FontWeight.w600),
                ),
                if (formattedDate.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    '· $formattedDate',
                    style: const TextStyle(color: AppColors.muted, fontSize: 10.5),
                  ),
                ],
                const Spacer(),
                // Compact Action Buttons
                if (isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. Reset Data Compact Button
                      InkWell(
                        onTap: () => _confirmDeleteUserData(userId, email),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFC48E1A), width: 0.9),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.rotateCcw, size: 11, color: Color(0xFF8B5E00)),
                              const SizedBox(width: 3),
                              Text(
                                AppTranslations.t('resetDataBtn', lang),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF8B5E00),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 2. Delete User Compact Button
                      InkWell(
                        onTap: () => _confirmDeleteUser(userId, email),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE53935),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.trash2, size: 11, color: Colors.white),
                              const SizedBox(width: 3),
                              Text(
                                AppTranslations.t('deleteUserBtn', lang),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
