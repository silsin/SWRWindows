import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/auth_wrapper.dart';
import 'providers/vpn_provider.dart';
import 'providers/auth_provider.dart';
import 'config/environment_config.dart';

void main() {
  // Set environment for Custom
  EnvironmentConfig.setEnvironment(Environment.custom);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => VPNProvider()),
        ChangeNotifierProvider(create: (context) => AuthProvider()),
      ],
      child: MaterialApp(
        title: 'My VPN Custom',
        theme: ThemeData(
          primarySwatch: Colors.purple,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF1A1A1A),
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}
