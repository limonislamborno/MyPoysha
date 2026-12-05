import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/constants.dart';
import '../../core/translations.dart';
import '../../core/ui_utils.dart';
import '../../widgets/glass_container.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../providers/dashboard_provider.dart';
import 'transactions_screen.dart';
import 'loans_screen.dart';
import 'reports_screen.dart';
import 'planner_screen.dart';
import 'admin_console_screen.dart';
import '../../widgets/add_transaction_sheet.dart';
import '../../widgets/add_loan_sheet.dart';
import '../../widgets/add_plan_sheet.dart';
import '../auth/login_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const List<String> _tabs = ['home', 'txns', 'loans', 'reports'];
  late PageController _pageController;
  int _currentIndex = 0;
  String? _activeSubScreen; // null, 'planner', or 'admin'
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String get _currentTab => _activeSubScreen ?? _tabs[_currentIndex];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTabSelected(String tabKey) {
    final index = _tabs.indexOf(tabKey);
    HapticFeedback.lightImpact();
    setState(() {
      _activeSubScreen = null;
      if (index != -1) {
        _currentIndex = index;
      }
    });

    if (index != -1 && _pageController.hasClients) {
      _pageController.jumpToPage(index);
    }
  }

  Widget _buildBody() {
    return Stack(
      children: [
        PageView(
          controller: _pageController,
          physics: _activeSubScreen != null
              ? const NeverScrollableScrollPhysics()
              : const BouncingScrollPhysics(),
          onPageChanged: (index) {
            if (_currentIndex != index) {
              HapticFeedback.lightImpact();
              setState(() {
                _currentIndex = index;
              });
            }
          },
          children: [
            _KeepAliveWrapper(child: _DashboardTab(onNavigate: _onTabSelected)),
            const _KeepAliveWrapper(child: TransactionsScreen()),
            const _KeepAliveWrapper(child: LoansScreen()),
            const _KeepAliveWrapper(child: ReportsScreen()),
          ],
        ),
        if (_activeSubScreen != null)
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2A1240), Color(0xFF5A2A6B), Color(0xFF8F3F63), Color(0xFFC9683F)],
                ),
              ),
              child: _activeSubScreen == 'planner'
                  ? const _KeepAliveWrapper(child: PlannerScreen())
                  : const _KeepAliveWrapper(child: AdminConsoleScreen()),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final userEmail = ref.watch(authServiceProvider).currentUser?.email ?? AppTranslations.t('demoUser', lang);

    return PopScope(
      canPop: _activeSubScreen == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _activeSubScreen != null) {
          setState(() {
            _activeSubScreen = null;
          });
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
      extendBodyBehindAppBar: true,
      extendBody: true,
      drawer: Drawer(
        backgroundColor: const Color.fromRGBO(20, 9, 32, 0.85),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.only(left: 20, right: 20, top: 60, bottom: 20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.sparkles, color: AppColors.gold, size: 18),
                      const SizedBox(width: 8),
                      Text(AppTranslations.t('appName', lang), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(AppTranslations.t('loggedInAs', lang), style: const TextStyle(fontSize: 11, color: Color(0xFFD6C3E8))),
                  Text(userEmail, style: const TextStyle(fontSize: 13, color: AppColors.gold, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                children: [
                  _buildDrawerItem(LucideIcons.home, 'navHome', 'home', lang),
                  _buildDrawerItem(LucideIcons.arrowLeftRight, 'navTxns', 'txns', lang),
                  _buildDrawerItem(LucideIcons.handCoins, 'navLoans', 'loans', lang),
                  _buildDrawerItem(LucideIcons.pieChart, 'navReports', 'reports', lang),
                  _buildDrawerItem(LucideIcons.notebookPen, 'navPlanner', 'planner', lang),
                  if (userEmail.trim().toLowerCase() == 'limonislamborno@gmail.com') ...[
                    const SizedBox(height: 8),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 8),
                    _buildDrawerItem(LucideIcons.shieldCheck, 'adminConsole', 'admin', lang),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: ListTile(
                leading: const Icon(LucideIcons.logOut, color: AppColors.gold, size: 20),
                title: Text(AppTranslations.t('logout', lang), style: const TextStyle(color: Color(0xFFEDE3F5), fontSize: 14)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onTap: () async {
                  final confirmed = await UiUtils.showConfirmDialog(
                    context: context,
                    title: AppTranslations.t('logout', lang),
                    message: lang == 'bn' ? 'আপনি কি নিশ্চিত যে লগআউট করতে চান?' : 'Are you sure you want to log out?',
                    icon: LucideIcons.logOut,
                    iconColor: AppColors.gold,
                    confirmText: AppTranslations.t('logout', lang),
                    cancelText: AppTranslations.t('cancel', lang),
                    confirmColor: AppColors.deepText,
                  );
                  if (confirmed != true) return;
                  await ref.read(authServiceProvider).logout();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A1240), Color(0xFF5A2A6B), Color(0xFF8F3F63), Color(0xFFC9683F)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(LucideIcons.menu, color: Colors.white),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        ),
                        const SizedBox(width: 12),
                        Text(AppTranslations.t('appName', lang), style: const TextStyle(color: Colors.white, fontSize: 18, letterSpacing: 0.3, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(languageProvider.notifier).state = lang == 'bn' ? 'en' : 'bn';
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          border: Border.all(color: Colors.white30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.languages, color: Color(0xFFF2E4C6), size: 14),
                            const SizedBox(width: 4),
                            Text(lang == 'bn' ? 'EN' : 'বাং', style: const TextStyle(color: Color(0xFFF2E4C6), fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildBody(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 74,
            decoration: const BoxDecoration(
              color: Color.fromRGBO(20, 9, 32, 0.65), // Dark glass
              border: Border(top: BorderSide(color: Colors.white24)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildBottomNavItem(LucideIcons.home, 'home', 'navHome', lang),
                _buildBottomNavItem(LucideIcons.arrowLeftRight, 'txns', 'navTxns', lang),
                _buildBottomNavItem(LucideIcons.handCoins, 'loans', 'navLoans', lang),
                _buildBottomNavItem(LucideIcons.pieChart, 'reports', 'navReports', lang),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: (_currentTab == 'home' || _currentTab == 'txns' || _currentTab == 'loans')
          ? Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.gold, Color(0xFFF0C563)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: FloatingActionButton(
                backgroundColor: Colors.transparent,
                elevation: 0,
                child: const Icon(LucideIcons.plus, color: Color(0xFF3B1E00), size: 24),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) {
                      if (_currentTab == 'loans') {
                        final activeLoanTab = ref.read(loanTabProvider);
                        return AddLoanSheet(initialType: activeLoanTab);
                      }
                      if (_currentTab == 'planner') return const AddPlanSheet();
                      if (_currentTab == 'txns') {
                        final activeTxnFilter = ref.read(transactionFilterProvider);
                        final defaultType = activeTxnFilter == 'income' ? 'income' : 'expense';
                        return AddTransactionSheet(initialType: defaultType);
                      }
                      return const AddTransactionSheet();
                    },
                  );
                },
              ),
            )
          : null,
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String translationKey, String tabKey, String lang) {
    final isActive = _currentTab == tabKey;
    return ListTile(
      leading: Icon(icon, color: isActive ? AppColors.gold : const Color(0xFFEDE3F5), size: 20),
      title: Text(AppTranslations.t(translationKey, lang), style: TextStyle(color: isActive ? AppColors.gold : const Color(0xFFEDE3F5), fontSize: 14, fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
      tileColor: isActive ? AppColors.gold.withOpacity(0.18) : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: () {
        Navigator.pop(context); // Close drawer
        if (tabKey == 'planner') {
          setState(() {
            _activeSubScreen = 'planner';
          });
        } else if (tabKey == 'admin') {
          setState(() {
            _activeSubScreen = 'admin';
          });
        } else {
          _onTabSelected(tabKey);
        }
      },
    );
  }

  Widget _buildBottomNavItem(IconData icon, String tabKey, String translationKey, String lang) {
    final isActive = _currentTab == tabKey;
    return Expanded(
      child: GestureDetector(
        onTap: () => _onTabSelected(tabKey),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive ? AppColors.gold.withOpacity(0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: isActive ? AppColors.gold : Colors.white60, size: 20),
              ),
              const SizedBox(height: 2),
              Text(
                AppTranslations.t(translationKey, lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isActive ? AppColors.gold : Colors.white60,
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeepAliveWrapper extends StatefulWidget {
  final Widget child;
  const _KeepAliveWrapper({required this.child});

  @override
  State<_KeepAliveWrapper> createState() => _KeepAliveWrapperState();
}

class _KeepAliveWrapperState extends State<_KeepAliveWrapper> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _DashboardTab extends ConsumerWidget {
  final Function(String) onNavigate;

  const _DashboardTab({required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    final dashboardAsync = ref.watch(dashboardProvider);

    return dashboardAsync.when(
      data: (data) {
        final double pocket = double.tryParse(data['pocketBalance'].toString()) ?? 0.0;
        final double income = double.tryParse(data['totalIncome'].toString()) ?? 0.0;
        final double expense = double.tryParse(data['totalExpense'].toString()) ?? 0.0;
        final double lentDue = double.tryParse(data['totalLentDue'].toString()) ?? 0.0;
        final double borrowDue = double.tryParse(data['totalBorrowedDue'].toString()) ?? 0.0;

        return RefreshIndicator(
          color: AppColors.gold,
          backgroundColor: const Color(0xFF2A1240),
          onRefresh: () async {
            ref.read(apiServiceProvider).markRefreshAll();
            ref.invalidate(dashboardProvider);
            ref.invalidate(transactionsProvider);
            ref.invalidate(loansProvider);
            ref.invalidate(plansProvider);
            ref.invalidate(monthlyTrendProvider);
            ref.invalidate(categoryBreakdownProvider);
            await ref.read(dashboardProvider.future);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            child: Column(
              children: [
                const SizedBox(height: 16),
              // Circular Gauge
              Container(
                width: 176,
                height: 176,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.goldSoft, width: 2, style: BorderStyle.solid),
                ),
                child: GlassContainer(
                  borderRadius: 100,
                  padding: EdgeInsets.zero,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 0,
                          centerSpaceRadius: 62,
                          startDegreeOffset: 270,
                          sections: [
                            PieChartSectionData(
                              value: pocket < 0 ? pocket.abs() : (pocket > 0 ? pocket : 0.0001),
                              color: pocket < 0 ? const Color(0xFFFF6F61) : AppColors.gold,
                              radius: 20,
                              showTitle: false,
                            ),
                            PieChartSectionData(
                              value: expense > 0 ? expense : 0.0001,
                              color: Colors.white30,
                              radius: 20,
                              showTitle: false,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(AppTranslations.t('inPocket', lang), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          Text(
                            UiUtils.formatAmount(pocket, lang),
                            style: TextStyle(
                              color: pocket < 0 ? const Color(0xFFFF9B8E) : Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Space Grotesk',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // 4 Stat Cards
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(child: _buildStatCard(AppTranslations.t('statIncome', lang), income, AppColors.income, LucideIcons.arrowUpRight, lang)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildStatCard(AppTranslations.t('statExpense', lang), expense, AppColors.expense, LucideIcons.arrowDownRight, lang)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(child: _buildStatCard(AppTranslations.t('statLent', lang), lentDue, AppColors.lent, LucideIcons.handCoins, lang)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildStatCard(AppTranslations.t('statBorrowed', lang), borrowDue, AppColors.borrow, LucideIcons.handCoins, lang)),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Recent Transactions Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(AppTranslations.t('recentTxns', lang), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                    GestureDetector(
                      onTap: () => onNavigate('txns'),
                      child: Text(AppTranslations.t('viewAll', lang), style: const TextStyle(color: AppColors.gold, fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Recent Transactions List
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Builder(
                  builder: (context) {
                    final recentList = (data['recentTransactions'] as List<dynamic>?) ?? [];
                    if (recentList.isEmpty) {
                      return GlassContainer(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(AppTranslations.t('noTxn', lang), style: const TextStyle(color: Colors.white70)),
                        ),
                      );
                    }
                    return Column(
                      children: recentList.map((txn) {
                        final isIncome = txn['type'] == 'income';
                        final rawCat = txn['categoryId']?.toString() ?? 'other';
                        final rawNote = txn['note']?.toString();
                        final cleanedNote = rawNote?.replaceAll(RegExp(r'\s*\(\s*(null)?\s*\)'), '').trim();
                        final note = (lang == 'bn' && cleanedNote != null && cleanedNote.startsWith('Repayment:'))
                            ? cleanedNote.replaceFirst('Repayment:', 'পরিশোধ:')
                            : cleanedNote;
                        final dateStr = txn['txnDate'] ?? '';

                        const Map<String, Map<String, String>> catLabels = {
                          'food': {'bn': 'খাবার', 'en': 'Food'},
                          'rent': {'bn': 'বাসাভাড়া', 'en': 'Rent'},
                          'transport': {'bn': 'যাতায়াত', 'en': 'Transport'},
                          'bills': {'bn': 'বিল', 'en': 'Bills'},
                          'shopping': {'bn': 'কেনাকাটা', 'en': 'Shopping'},
                          'health': {'bn': 'স্বাস্থ্য', 'en': 'Health'},
                          'education': {'bn': 'শিক্ষা', 'en': 'Education'},
                          'family_support': {'bn': 'বাড়ি / পরিবার', 'en': 'Home / Family'},
                          'tour': {'bn': 'ভ্রমণ / বাড়ি যাওয়া', 'en': 'Tour / Travel'},
                          'personal': {'bn': 'টুকিটাকি / ব্যক্তিগত', 'en': 'Personal / Pocket'},
                          'other': {'bn': 'অন্যান্য', 'en': 'Other'},
                          'loan_given': {'bn': 'ধার দেওয়া', 'en': 'Loan given'},
                          'loan_repay_expense': {'bn': 'ধার শোধ করলাম', 'en': 'Loan repaid by me'},
                          'salary': {'bn': 'বেতন', 'en': 'Salary'},
                          'business': {'bn': 'ব্যবসা', 'en': 'Business'},
                          'tada': {'bn': 'টিএ/ডিএ', 'en': 'TA/DA'},
                          'tuition': {'bn': 'টিউশন', 'en': 'Tuition'},
                          'other_income': {'bn': 'অন্যান্য আয়', 'en': 'Other income'},
                          'loan_taken': {'bn': 'ধার নেওয়া', 'en': 'Loan taken'},
                          'loan_repay_income': {'bn': 'ধার ফেরত পেলাম', 'en': 'Loan repaid to me'},
                          'prev_month_income': {'bn': 'গত মাসের ব্যালেন্স', 'en': 'Previous Month Balance'},
                          'prev_month_expense': {'bn': 'গত মাসের ঘাটতি', 'en': 'Previous Month Deficit'},
                        };
                        final String label = catLabels[rawCat]?[lang] ?? rawCat;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: GlassContainer(
                            padding: const EdgeInsets.all(12),
                            borderRadius: 14,
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: (isIncome ? AppColors.income : AppColors.expense).withOpacity(0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: isIncome
                                      ? const Icon(LucideIcons.arrowUpRight, color: AppColors.income, size: 16)
                                      : const Icon(LucideIcons.arrowDownRight, color: AppColors.expense, size: 16),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                      if (note != null && note.toString().isNotEmpty || dateStr.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            '${note != null && note.toString().isNotEmpty ? note : ''}${note != null && note.toString().isNotEmpty && dateStr.isNotEmpty ? " · " : ""}${UiUtils.formatDate(dateStr, lang, format: "MMM d")}',
                                            style: const TextStyle(color: Colors.white60, fontSize: 10.5),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${isIncome ? '+' : '-'}${UiUtils.formatAmount(txn['amount'], lang)}',
                                  style: TextStyle(
                                    color: isIncome ? AppColors.income : AppColors.expense,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
              const SizedBox(height: 120), // Padding to clear bottom navigation bar and FAB
            ],
          ),
        ),
      );
    },
      loading: () => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.gold),
            const SizedBox(height: 14),
            Text(
              lang == 'bn' ? 'ডেটা লোড হচ্ছে...' : 'Loading your data...',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      ),
      error: (err, stack) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GlassContainer(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.wifiOff, color: AppColors.gold, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    lang == 'bn' ? 'তথ্য লোড করা যায়নি' : 'Unable to load data',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lang == 'bn' ? 'অনুগ্রহ করে ইন্টারনেট চেক করে আবার চেষ্টা করুন' : 'Please check your connection and try again',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.ink,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => ref.invalidate(dashboardProvider),
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                    label: Text(lang == 'bn' ? 'পুনরায় চেষ্টা করুন' : 'Retry'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String label, double value, Color color, IconData icon, String lang) {
    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
              Icon(icon, color: color, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          Text(UiUtils.formatAmount(value, lang), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Space Grotesk')),
        ],
      ),
    );
  }
}
