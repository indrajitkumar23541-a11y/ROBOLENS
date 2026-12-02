import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../onboarding/screens/choose_interest_screen.dart';
import 'login_screen.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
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

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final regRes = await _apiClient.register(email: email, password: password);
    if (!mounted) return;

    if (!regRes.success) {
      setState(() {
        _isLoading = false;
        _errorMessage = regRes.errorMessage ?? 'Registration failed';
      });
      return;
    }

    final loginRes = await _apiClient.login(email: email, password: password);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (loginRes.success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ChooseInterestScreen(userEmail: email),
        ),
      );
    } else {
      setState(() => _errorMessage = loginRes.errorMessage ?? 'Login after signup failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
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
                    'Create your\nAccount',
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
                    hintText: 'Password (8+ chars, letters & digits)',
                    prefixIcon: Icons.lock_rounded,
                    isPassword: true,
                    validator: (v) {
                      if (v == null || v.length < 8) {
                        return 'Minimum 8 characters required';
                      }
                      if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
                        return 'Include both letters and numbers';
                      }
                      return null;
                    },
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
                  const SizedBox(height: 18),

                  CoralPillButton(
                    label: 'Sign up',
                    isLoading: _isLoading,
                    onPressed: _submit,
                  ),

                  const SizedBox(height: 36),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Already have an account? ',
                        style: TextStyle(color: RoboColors.textMuted),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                          );
                        },
                        child: const Text(
                          'Sign in',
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
