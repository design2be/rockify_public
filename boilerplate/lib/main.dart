import 'package:flutter/material.dart';

import 'screens/main_view.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';

void main() {
  runApp(const DashboardApp());
}

class DashboardApp extends StatelessWidget {
  const DashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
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
