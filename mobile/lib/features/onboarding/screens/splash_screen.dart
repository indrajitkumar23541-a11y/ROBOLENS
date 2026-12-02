import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../authentication/screens/lets_you_in_screen.dart';
import '../../../main.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;

    final token = await TokenStorage.getAccessToken();
    final onboardingDone = await TokenStorage.isOnboardingDone();
    if (!mounted) return;

    Widget nextScreen;
    if (token != null && token.isNotEmpty) {
      nextScreen = const MainNavigationScreen();
    } else if (!onboardingDone) {
      nextScreen = const OnboardingScreen();
    } else {
      nextScreen = const LetsYouInScreen();
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 84,
                height: 84,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1116),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: RoboColors.coral.withOpacity(0.28),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: RoboColors.coral.withOpacity(0.28),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'assets/logo.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'ROBOLENS',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Every Action Teaches AI.',
                style: TextStyle(
                  fontSize: 13,
                  color: RoboColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(flex: 2),
              const CoralDottedSpinner(size: 52),
              const SizedBox(height: 44),
            ],
          ),
        ),
      ),
    );
  }
}
