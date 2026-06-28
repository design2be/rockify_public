import 'package:flutter/material.dart';

import 'config/app_config.dart';
import 'screens/main_view.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';

void main() {
  runApp(const RockifyApp());
}

class RockifyApp extends StatelessWidget {
  const RockifyApp({super.key});

  static const _backgroundColor = Color(0xFFF2EDE9);
  static const _primaryColor = Color(0xFFD3BAA3);
  static const _secondaryColor = Color(0xFF3F444A);
  static const _onPrimaryColor = Color(0xFF2A211E);
  static const _onSecondaryColor = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: _primaryColor,
          brightness: Brightness.light,
        ).copyWith(
          primary: _primaryColor,
          onPrimary: _onPrimaryColor,
          secondary: _secondaryColor,
          onSecondary: _onSecondaryColor,
          surface: _backgroundColor,
        );

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        primaryColor: _primaryColor,
        scaffoldBackgroundColor: _backgroundColor,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          color: Colors.white.withValues(alpha: 0.78),
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
        useMaterial3: true,
      ),
      initialRoute: OnboardingScreen.routeName,
      routes: {
        OnboardingScreen.routeName: (context) => const OnboardingScreen(),
        MainView.routeName: (context) => const MainView(),
        SettingsScreen.routeName: (context) => const SettingsScreen(),
      },
    );
  }
}
