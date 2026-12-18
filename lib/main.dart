// lib/main.dart
//
// The whole app wiring. The look follows the iOS conventions the rest of the
// screens assume: grouped background, white inset groups, one tint colour.

import 'package:flutter/material.dart';

import 'screens/today_screen.dart';

void main() => runApp(const FieldLogApp());

/// iOS system colours, named once so the screens read cleanly.
class AppColors {
  static const groupedBackground = Color(0xFFF2F2F7);
  static const group = Colors.white;
  static const tint = Color(0xFF007AFF);
  static const label = Color(0xFF1C1C1E);
  static const secondaryLabel = Color(0xFF8A8A8E);
  static const separator = Color(0xFFE5E5EA);
  static const green = Color(0xFF34C759);
  static const orange = Color(0xFFFF9500);
  static const red = Color(0xFFFF3B30);
}

class FieldLogApp extends StatelessWidget {
  const FieldLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.tint,
          primary: AppColors.tint,
        ),
        scaffoldBackgroundColor: AppColors.groupedBackground,
        splashFactory: NoSplash.splashFactory,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const TodayScreen(),
    );
  }
}
