import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../../main.dart';
import 'create_account_screen.dart';
import 'login_screen.dart';

class LetsYouInScreen extends StatefulWidget {
  const LetsYouInScreen({super.key});

  @override
  State<LetsYouInScreen> createState() => _LetsYouInScreenState();
}

class _LetsYouInScreenState extends State<LetsYouInScreen> {
  final _apiClient = ApiClient();
  bool _isLoading = false;

  Future<void> _quickPersonaLogin(String email, String password) async {
    setState(() => _isLoading = true);
    final res = await _apiClient.login(email: email, password: password);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res.success) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.errorMessage ?? 'Could not sign in')),
      );
    }
  }

  Widget _socialTile({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _isLoading ? null : onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          decoration: BoxDecoration(
            color: RoboColors.bgSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RoboColors.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
      ),
      body: SafeArea(
        child: ResponsiveFrame(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(
              children: [
                Container(
                  width: 156,
                  height: 156,
                  decoration: const BoxDecoration(
                    color: RoboColors.bgSurface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.precision_manufacturing_rounded,
                    size: 74,
                    color: RoboColors.coral,
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  "Let's you in",
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 26),

                _socialTile(
                  icon: Icons.videocam_rounded,
                  iconColor: RoboColors.coral,
                  label: 'Continue as Contributor',
                  onTap: () => _quickPersonaLogin(
                    'contributor@robolens.ai',
                    'ContributorPassword123!',
                  ),
                ),
                _socialTile(
                  icon: Icons.verified_rounded,
                  iconColor: RoboColors.emerald,
                  label: 'Continue as QA Reviewer',
                  onTap: () => _quickPersonaLogin(
                    'reviewer@robolens.ai',
                    'ReviewerPassword123!',
                  ),
                ),
                _socialTile(
                  icon: Icons.science_rounded,
                  iconColor: Colors.lightBlueAccent,
                  label: 'Continue as Robotics Lab',
                  onTap: () => _quickPersonaLogin(
                    'researcher@physical-ai.org',
                    'EnterprisePassword123!',
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: RoboColors.borderSubtle)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          'or',
                          style: TextStyle(
                            color: RoboColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: RoboColors.borderSubtle)),
                    ],
                  ),
                ),

                CoralPillButton(
                  label: 'Sign in with password',
                  isLoading: _isLoading,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  },
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      "Don't have an account? ",
                      style: TextStyle(color: RoboColors.textMuted),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CreateAccountScreen()),
                        );
                      },
                      child: const Text(
                        'Sign up',
                        style: TextStyle(
                          color: RoboColors.coral,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
