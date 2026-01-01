import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'screens/auth_wrapper.dart';
import 'providers/vpn_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/protocol_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/language_provider.dart';
import 'services/notification_permission_service.dart';
import 'l10n/app_localizations.dart';
import 'config/environment_config.dart';

void main() async {
  // Initialize Flutter bindings
  WidgetsFlutterBinding.ensureInitialized();

  // Use SWR panel APIs only (match IVPNApi.java)
  EnvironmentConfig.setEnvironment(Environment.swr);

  // Request notification permission
  await NotificationPermissionService().requestNotificationPermission();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => LanguageProvider()),
        ChangeNotifierProvider(create: (context) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, VPNProvider>(
          create: (context) => VPNProvider(),
          update: (context, authProvider, vpnProvider) {
            vpnProvider?.setAuthProvider(authProvider);
            return vpnProvider ?? VPNProvider();
          },
        ),
        ChangeNotifierProvider(create: (context) => ProtocolProvider()),
        ChangeNotifierProvider(create: (context) => NotificationProvider()),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, languageProvider, child) {
          return MaterialApp(
            title: 'My VPN',
            theme: ThemeData(
              primarySwatch: Colors.blue,
              brightness: Brightness.dark,
              scaffoldBackgroundColor: const Color(0xFF1A1A1A),
            ),
            // Localization support
            locale: languageProvider.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const AuthWrapper(),
          );
        },
      ),
    );
  }
}
