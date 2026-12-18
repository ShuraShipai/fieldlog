// lib/main.dart
//
// The whole app wiring: one MaterialApp, and TodayScreen as home.

import 'package:flutter/material.dart';

import 'screens/today_screen.dart';

void main() => runApp(const FieldLogApp());

class FieldLogApp extends StatelessWidget {
  const FieldLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF00695C),
      ),
      home: const TodayScreen(),
    );
  }
}
