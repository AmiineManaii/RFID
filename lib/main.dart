import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'login_screen.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const LabGuardApp());
}

class AppColors {
  static const Color darkBlue = Color(0xFF0F2537);
  static const Color tealAccent = Color(0xFF14B8A6);
  static const Color lightBlueFill = Color(0xFFE0F2FE);
  static const Color lightBlueText = Color(0xFF0369A1);
  static const Color lightGrayBg = Color(0xFFF4F6F9);
  static const Color slateText = Color(0xFF64748B);
  static const Color borderGray = Color(0xFFE2E8F0);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color errorRed = Color(0xFFDC2626);
}

Route<T> createSmoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 360),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.05, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final ValueNotifier<ThemeMode> themeModeNotifier =
    ValueNotifier<ThemeMode>(ThemeMode.light);

class LabGuardApp extends StatelessWidget {
  const LabGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'LabGuard Administration',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: AppColors.lightGrayBg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.darkBlue,
              primary: AppColors.darkBlue,
              secondary: AppColors.tealAccent,
              brightness: Brightness.light,
            ),
            fontFamily: 'Roboto',
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF0F172A),
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.tealAccent,
              primary: AppColors.tealAccent,
              secondary: AppColors.tealAccent,
              brightness: Brightness.dark,
            ),
            fontFamily: 'Roboto',
          ),
          home: const LoginScreen(),
        );
      },
    );
  }
}