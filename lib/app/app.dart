import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/auth/login_screen.dart';
import '../screens/main/main_navigation_screen.dart';
import '../widgets/brand_logo.dart';
import 'theme.dart';

class AiBizWiseApp extends StatelessWidget {
  const AiBizWiseApp({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI-BizWise',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: firebaseReady
          ? const _AuthenticationGate()
          : const _FirebaseSetupScreen(),
    );
  }
}

class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.pageBackground,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: BrandLogo(height: 192)),
            SizedBox(height: 16),
            CircularProgressIndicator(color: AppColors.aiAccent),
          ],
        ),
      ),
    );
  }
}

class _AuthenticationGate extends StatelessWidget {
  const _AuthenticationGate();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _StatusScreen(
            title: 'Unable To Check Your Sign-In Status',
            message: 'Please check your connection and restart the app.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const BrandSplash();
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        return MainNavigationScreen(user: user);
      },
    );
  }
}

class _FirebaseSetupScreen extends StatelessWidget {
  const _FirebaseSetupScreen();

  @override
  Widget build(BuildContext context) {
    return const _StatusScreen(
      title: 'Firebase Setup Is Required',
      message:
          'Connect this app to your Firebase project, then restart it. No account information was changed.',
    );
  }
}

class _StatusScreen extends StatelessWidget {
  const _StatusScreen({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
