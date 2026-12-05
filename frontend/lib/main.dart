import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/constants.dart';
import 'core/translations.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'screens/auth/login_screen.dart';
import 'screens/dashboard/home_screen.dart';

const Duration kInactivityTimeout = Duration(minutes: 20);
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // TODO: Replace with your actual Supabase URL and Anon Key
  await Supabase.initialize(
    url: 'https://ihnvsbjayzebmtouravh.supabase.co',
    anonKey: 'sb_publishable_-LNf1Y1z5sexOzmDg1JFqw_eZ1SZH8n',
  );

  runApp(
    const ProviderScope(
      child: MyPoyshaApp(),
    ),
  );
}

class MyPoyshaApp extends ConsumerStatefulWidget {
  const MyPoyshaApp({super.key});

  @override
  ConsumerState<MyPoyshaApp> createState() => _MyPoyshaAppState();
}

class _MyPoyshaAppState extends ConsumerState<MyPoyshaApp> with WidgetsBindingObserver {
  Timer? _inactivityTimer;
  StreamSubscription<AuthState>? _authSubscription;
  DateTime _lastActivity = DateTime.now();
  DateTime _lastPersisted = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() => ref.read(apiServiceProvider).warmupServer());
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn) {
        _lastActivity = DateTime.now();
        _lastPersisted = _lastActivity;
        AuthService.recordActivityTimestamp(_lastActivity);
        _startTimer(kInactivityTimeout);
      } else if (data.event == AuthChangeEvent.signedOut) {
        _inactivityTimer?.cancel();
      }
    });
    if (Supabase.instance.client.auth.currentSession != null) {
      _startTimer(kInactivityTimeout);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  void _startTimer(Duration duration) {
    _inactivityTimer?.cancel();
    if (Supabase.instance.client.auth.currentSession == null) return;
    _inactivityTimer = Timer(duration, _handleInactivityTimeout);
  }

  void _recordUserActivity() {
    if (_isLoggingOut || Supabase.instance.client.auth.currentSession == null) return;
    final now = DateTime.now();
    _lastActivity = now;
    _startTimer(kInactivityTimeout);
    if (now.difference(_lastPersisted) >= const Duration(seconds: 15)) {
      _lastPersisted = now;
      AuthService.recordActivityTimestamp(now);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (Supabase.instance.client.auth.currentSession == null) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      AuthService.recordActivityTimestamp(_lastActivity);
    } else if (state == AppLifecycleState.resumed) {
      final elapsed = DateTime.now().difference(_lastActivity);
      if (elapsed >= kInactivityTimeout) {
        _handleInactivityTimeout();
      } else {
        _startTimer(kInactivityTimeout - elapsed);
      }
    }
  }

  Future<void> _handleInactivityTimeout() async {
    if (_isLoggingOut || Supabase.instance.client.auth.currentSession == null) return;
    _isLoggingOut = true;
    _inactivityTimer?.cancel();
    try {
      await ref.read(authServiceProvider).logout();
    } catch (_) {}

    final lang = ref.read(languageProvider);
    final msg = AppTranslations.t('sessionExpired', lang);
    appNavigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => LoginScreen(initialError: msg)),
      (route) => false,
    );
    _isLoggingOut = false;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'MyPoysha',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.hindSiliguriTextTheme(),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: AppColors.gold,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
            TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),
      builder: (context, child) {
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _recordUserActivity(),
          onPointerMove: (_) => _recordUserActivity(),
          onPointerSignal: (_) => _recordUserActivity(),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const InitialAuthWrapper(),
    );
  }
}

class InitialAuthWrapper extends ConsumerStatefulWidget {
  final String? initialError;
  const InitialAuthWrapper({super.key, this.initialError});

  @override
  ConsumerState<InitialAuthWrapper> createState() => _InitialAuthWrapperState();
}

class _InitialAuthWrapperState extends ConsumerState<InitialAuthWrapper> {
  bool _isChecking = true;
  String? _authError;

  @override
  void initState() {
    super.initState();
    _authError = widget.initialError;
    _verifyActiveSession();
  }

  Future<void> _verifyActiveSession() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      final lastMs = await AuthService.getLastActivityTimestamp();
      if (lastMs != null) {
        final elapsed = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(lastMs));
        if (elapsed >= kInactivityTimeout) {
          await ref.read(authServiceProvider).logout();
          final lang = ref.read(languageProvider);
          if (mounted) {
            setState(() {
              _authError = AppTranslations.t('sessionExpired', lang);
              _isChecking = false;
            });
          }
          return;
        }
      }
      await AuthService.recordActivityTimestamp();

      // Show HomeScreen right away without blocking on network; verify status in background
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
      _verifyAccountStatusInBackground();
      return;
    }
    if (mounted) {
      setState(() {
        _isChecking = false;
      });
    }
  }

  Future<void> _verifyAccountStatusInBackground() async {
    try {
      await ref.read(apiServiceProvider).checkAccountStatus();
    } catch (e) {
      if (e is InactiveAccountException || e.toString().contains('USER_INACTIVE')) {
        await ref.read(authServiceProvider).logout();
        final lang = ref.read(languageProvider);
        appNavigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => LoginScreen(initialError: AppTranslations.t('inactiveUserNotice', lang)),
          ),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A1240), Color(0xFF5A2A6B), Color(0xFF8F3F63), Color(0xFFC9683F)],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: AppColors.gold),
          ),
        ),
      );
    }

    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      return const HomeScreen();
    } else {
      return LoginScreen(initialError: _authError);
    }
  }
}
