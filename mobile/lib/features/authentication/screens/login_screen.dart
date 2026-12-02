import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../../main.dart';
import 'create_account_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({super.key, this.onLoginSuccess});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(text: 'contributor@robolens.ai');
  final _passwordController = TextEditingController(text: 'ContributorPassword123!');
  final _apiClient = ApiClient();

  bool _rememberMe = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await _apiClient.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res.success) {
      if (widget.onLoginSuccess != null) {
        widget.onLoginSuccess!();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
          (route) => false,
        );
      }
    } else {
      setState(() => _errorMessage = res.errorMessage ?? 'Authentication failed');
    }
  }

  Widget _miniSocialIcon(IconData icon, Color color, String email, String pass) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        _emailController.text = email;
        _passwordController.text = pass;
        _submit();
      },
      child: Container(
        width: 72,
        height: 54,
        decoration: BoxDecoration(
          color: RoboColors.bgSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: RoboColors.borderSubtle),
        ),
        child: Icon(icon, color: color, size: 24),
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Login to your\nAccount',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 28),

                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: RoboColors.coralSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RoboColors.coral),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: RoboColors.coral, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),

                  DarkIconInput(
                    controller: _emailController,
                    hintText: 'Email',
                    prefixIcon: Icons.email_rounded,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                  ),
                  const SizedBox(height: 16),
                  DarkIconInput(
                    controller: _passwordController,
                    hintText: 'Password',
                    prefixIcon: Icons.lock_rounded,
                    isPassword: true,
                    validator: (v) =>
                        (v == null || v.length < 6) ? 'Enter your password' : null,
                  ),
                  const SizedBox(height: 14),

                  Center(
                    child: InkWell(
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: _rememberMe,
                            activeColor: RoboColors.coral,
                            side: const BorderSide(color: RoboColors.coral, width: 2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            onChanged: (v) => setState(() => _rememberMe = v ?? true),
                          ),
                          const Text(
                            'Remember me',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  CoralPillButton(
                    label: 'Sign in',
                    isLoading: _isLoading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 18),

                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ForgotPasswordScreen(
                              initialEmail: _emailController.text.trim(),
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Forgot the password?',
                        style: TextStyle(
                          color: RoboColors.coral,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
                            'or continue with',
                            style: TextStyle(color: RoboColors.textSecondary, fontSize: 13),
                          ),
                        ),
                        Expanded(child: Divider(color: RoboColors.borderSubtle)),
                      ],
                    ),
                  ),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _miniSocialIcon(
                        Icons.videocam_rounded,
                        RoboColors.coral,
                        'contributor@robolens.ai',
                        'ContributorPassword123!',
                      ),
                      _miniSocialIcon(
                        Icons.verified_rounded,
                        RoboColors.emerald,
                        'reviewer@robolens.ai',
                        'ReviewerPassword123!',
                      ),
                      _miniSocialIcon(
                        Icons.admin_panel_settings_rounded,
                        Colors.lightBlueAccent,
                        'admin@robolens.ai',
                        'AdminPassword123!',
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account? ",
                        style: TextStyle(color: RoboColors.textMuted),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).pushReplacement(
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
