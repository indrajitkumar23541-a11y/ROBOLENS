import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../authentication/screens/lets_you_in_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    (
      title: 'Capture real-world\nactions from anywhere',
      subtitle: 'Record crisp egocentric robotics demonstrations right from your phone or tablet.',
      icon: Icons.play_circle_fill_rounded,
      accentIcon: Icons.camera_alt_rounded,
    ),
    (
      title: 'Verify actions with AI\nand human precision',
      subtitle: 'Automated motion segmentation detects reach, grasp, transport, and placement phases.',
      icon: Icons.auto_awesome_rounded,
      accentIcon: Icons.timeline_rounded,
    ),
    (
      title: 'Export LeRobot & RLDS\ndatasets right now!',
      subtitle: 'Turn verified human demonstrations into production-grade Physical AI training data.',
      icon: Icons.rocket_launch_rounded,
      accentIcon: Icons.hub_rounded,
    ),
  ];

  Future<void> _finishOnboarding() async {
    await TokenStorage.setOnboardingDone(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LetsYouInScreen()),
    );
  }

  void _nextSlide() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _finishOnboarding,
                    child: const Text(
                      'Skip',
                      style: TextStyle(
                        color: RoboColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (idx) => setState(() => _currentPage = idx),
                    itemBuilder: (context, idx) {
                      final slide = _slides[idx];
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final circleSize = constraints.maxHeight < 440 ? 176.0 : 240.0;
                          final iconSize = constraints.maxHeight < 440 ? 84.0 : 112.0;
                          final gap = constraints.maxHeight < 440 ? 20.0 : 36.0;
                          return Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: circleSize,
                                    height: circleSize,
                                    decoration: const BoxDecoration(
                                      color: RoboColors.bgSurface,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Icon(
                                          slide.icon,
                                          size: iconSize,
                                          color: RoboColors.coral,
                                        ),
                                        Positioned(
                                          right: circleSize * 0.175,
                                          bottom: circleSize * 0.175,
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: RoboColors.bgCanvas,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: RoboColors.coral,
                                                width: 2,
                                              ),
                                            ),
                                            child: Icon(
                                              slide.accentIcon,
                                              size: 24,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  Text(
                                    slide.title,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      height: 1.2,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    slide.subtitle,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: RoboColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (idx) {
                    final active = idx == _currentPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? RoboColors.coral : RoboColors.secondaryPill,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 28),
                CoralPillButton(
                  label: _currentPage == _slides.length - 1 ? 'Get Started' : 'Next',
                  onPressed: _nextSlide,
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
