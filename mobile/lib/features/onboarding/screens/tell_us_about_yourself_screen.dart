import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import 'birthday_screen.dart';

class TellUsAboutYourselfScreen extends StatefulWidget {
  final String? userEmail;

  const TellUsAboutYourselfScreen({super.key, this.userEmail});

  @override
  State<TellUsAboutYourselfScreen> createState() => _TellUsAboutYourselfScreenState();
}

class _TellUsAboutYourselfScreenState extends State<TellUsAboutYourselfScreen> {
  String _selectedRole = 'Contributor';

  Future<void> _next({bool skip = false}) async {
    if (!skip) {
      await TokenStorage.saveProfileExtras(roleIntent: _selectedRole);
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BirthdayScreen(userEmail: widget.userEmail),
      ),
    );
  }

  Widget _circleOption({
    required String value,
    required IconData icon,
    required String label,
    required String caption,
  }) {
    final active = _selectedRole == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedRole = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 184,
        height: 184,
        decoration: BoxDecoration(
          color: active ? RoboColors.coral : RoboColors.bgSurface,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? RoboColors.coralBright : RoboColors.borderSubtle,
            width: 2,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: RoboColors.coral.withOpacity(0.38),
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                ]
              : [],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 52, color: Colors.white),
            const SizedBox(height: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              style: TextStyle(
                fontSize: 11.5,
                color: active ? Colors.white.withOpacity(0.9) : RoboColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Tell Us About Yourself')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose your primary ROBOLENS focus to customize capture workflows and task rewards.',
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _circleOption(
                            value: 'Contributor',
                            icon: Icons.videocam_rounded,
                            label: 'Contributor',
                            caption: 'Record & Earn Rewards',
                          ),
                          const SizedBox(height: 26),
                          _circleOption(
                            value: 'Researcher',
                            icon: Icons.precision_manufacturing_rounded,
                            label: 'Researcher',
                            caption: 'QA Review & Datasets',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryPillButton(
                        label: 'Skip',
                        onPressed: () => _next(skip: true),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoralPillButton(
                        label: 'Continue',
                        onPressed: () => _next(),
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
