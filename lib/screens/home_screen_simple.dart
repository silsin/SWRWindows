import 'package:flutter/material.dart';
import 'home_screen.dart';

/// Simple theme home screen
/// This is a wrapper that forces the simple theme
class HomeScreenSimple extends StatelessWidget {
  const HomeScreenSimple({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeScreen(initialTheme: 'simple');
  }
}
