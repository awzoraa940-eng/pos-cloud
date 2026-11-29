import 'package:flutter/material.dart';
import 'screens/login_screen.dart';

void main() => runApp(const PosApp());

class PosApp extends StatelessWidget {
  const PosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POS Cloud + CRM',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1A3A6B),
        fontFamily: 'Roboto',
      ),
      home: const LoginScreen(),
    );
  }
}
