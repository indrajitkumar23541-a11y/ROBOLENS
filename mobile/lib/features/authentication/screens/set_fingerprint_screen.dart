import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../../main.dart';

class SetFingerprintScreen extends StatefulWidget {
  const SetFingerprintScreen({super.key});

  @override
  State<SetFingerprintScreen> createState() => _SetFingerprintScreenState();
}

class _SetFingerprintScreenState extends State<SetFingerprintScreen> {
  bool _scanned = false;

  Future<void> _finish({required bool biometric}) async {
    await TokenStorage.saveProfileExtras(biometricEnabled: biometric);
    if (!mounted) return;
    await showCongratulationsModal(
      context,
      title: 'Congratulations!',
      message:
          'Your ROBOLENS account is ready to use. You will be redirected to the Home feed in a moment.',
      onComplete: () {
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
          (route) => false,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Set Your Fingerprint')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                const Text(
                  'Add a fingerprint to unlock ROBOLENS quickly before recording sessions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => setState(() => _scanned = true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 210,
                    height: 210,
                    decoration: BoxDecoration(
                      color: _scanned ? RoboColors.bgFocusCoral : RoboColors.bgSurface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _scanned ? RoboColors.coral : RoboColors.borderSubtle,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.fingerprint_rounded,
                      size: 132,
                      color: _scanned ? RoboColors.coralBright : RoboColors.coral,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  _scanned
                      ? 'Biometric preference verified! Tap Continue.'
                      : 'Tap the fingerprint icon to enable quick unlock.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryPillButton(
                        label: 'Skip',
                        onPressed: () => _finish(biometric: false),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoralPillButton(
                        label: 'Continue',
                        onPressed: () => _finish(biometric: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
