import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'providers/user_provider.dart';
import 'screens/dashboard/home_shell.dart';
import 'screens/onboarding/onboarding_screen.dart';

class FitGApp extends StatelessWidget {
  const FitGApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FitG',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    if (user.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return user.hasProfile ? const HomeShell() : const OnboardingScreen();
  }
}
