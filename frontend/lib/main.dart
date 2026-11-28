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

class MyPoyshaApp extends StatelessWidget {
  const MyPoyshaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
      try {
        await ref.read(apiServiceProvider).checkAccountStatus();
      } catch (e) {
        if (e is InactiveAccountException || e.toString().contains('USER_INACTIVE')) {
          await ref.read(authServiceProvider).logout();
          final lang = ref.read(languageProvider);
          if (mounted) {
            setState(() {
              _authError = AppTranslations.t('inactiveUserNotice', lang);
              _isChecking = false;
            });
            return;
          }
        }
      }
    }
    if (mounted) {
      setState(() {
        _isChecking = false;
      });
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
