import 'package:flutter/material.dart';
import 'home_screen.dart';

/// Minimal theme home screen
/// This is a wrapper that forces the minimal theme
class HomeScreenMinimal extends StatelessWidget {
  const HomeScreenMinimal({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeScreen(initialTheme: 'minimal');
  }
}
