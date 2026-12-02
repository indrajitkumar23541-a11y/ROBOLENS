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
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [RoboColors.coral, RoboColors.coralBright],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: RoboColors.coral.withOpacity(0.45),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.videocam_rounded,
                  size: 48,
                  color: Colors.white,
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
