import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import 'login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _apiClient = ApiClient();
  late final TextEditingController _emailCtrl;
  String _channel = 'email';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your account email address.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    final res = await _apiClient.forgotPassword(email: email, channel: _channel);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res.success && res.data != null) {
      final devOtp = res.data!['dev_otp'] as String?;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OtpVerifyScreen(
            email: email,
            channel: _channel,
            devOtpHint: devOtp,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.errorMessage ?? 'Could not send reset code')),
      );
    }
  }

  Widget _channelCard({
    required String value,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _channel == value;
    return GestureDetector(
      onTap: () => setState(() => _channel = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected ? RoboColors.bgFocusCoral : RoboColors.bgSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? RoboColors.coral : RoboColors.borderSubtle,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: RoboColors.coralSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: RoboColors.coral, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: RoboColors.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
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
      appBar: AppBar(title: const Text('Forgot Password')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 164,
                    height: 164,
                    decoration: const BoxDecoration(
                      color: RoboColors.bgSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      size: 82,
                      color: RoboColors.coral,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Select which contact details should we use to reset your password',
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                DarkIconInput(
                  controller: _emailCtrl,
                  hintText: 'Account Email',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                _channelCard(
                  value: 'sms',
                  icon: Icons.sms_rounded,
                  title: 'via SMS:',
                  subtitle: '+91 ••• ••• 9042',
                ),
                const SizedBox(height: 14),
                _channelCard(
                  value: 'email',
                  icon: Icons.email_rounded,
                  title: 'via Email:',
                  subtitle: _emailCtrl.text.trim().isNotEmpty
                      ? _emailCtrl.text.trim()
                      : 'contributor@robolens.ai',
                ),
                const SizedBox(height: 28),
                CoralPillButton(
                  label: 'Continue',
                  isLoading: _isLoading,
                  onPressed: _sendCode,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OtpVerifyScreen extends StatefulWidget {
  final String email;
  final String channel;
  final String? devOtpHint;

  const OtpVerifyScreen({
    super.key,
    required this.email,
    required this.channel,
    this.devOtpHint,
  });

  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final _apiClient = ApiClient();
  String _otp = '';
  int _secondsLeft = 55;
  Timer? _countdown;
  bool _verifying = false;
  late String? _devOtpHint;

  @override
  void initState() {
    super.initState();
    _devOtpHint = widget.devOtpHint;
    _startTimer();
  }

  void _startTimer() {
    _countdown?.cancel();
    setState(() => _secondsLeft = 55);
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        t.cancel();
      }
      if (mounted) setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, 55));
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_otp.length < 4) return;
    setState(() => _verifying = true);
    final res = await _apiClient.verifyOtp(email: widget.email, otp: _otp);
    if (!mounted) return;
    setState(() => _verifying = false);

    if (res.success && res.data != null) {
      final resetToken = res.data!['reset_token'] as String;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CreateNewPasswordScreen(
            email: widget.email,
            resetToken: resetToken,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.errorMessage ?? 'Invalid verification code')),
      );
    }
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0) return;
    final res = await _apiClient.forgotPassword(email: widget.email, channel: widget.channel);
    if (!mounted) return;
    setState(() => _devOtpHint = res.data?['dev_otp'] as String?);
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Forgot Password')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Text(
                  'Code has been sent to ${widget.email}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: RoboColors.textSecondary, fontSize: 14),
                ),
                if (_devOtpHint != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: RoboColors.coralSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Dev OTP Code: $_devOtpHint',
                      style: const TextStyle(
                        color: RoboColors.coralBright,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(4, (idx) {
                    final hasChar = idx < _otp.length;
                    final isCurrent = idx == _otp.length;
                    return Container(
                      width: 66,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? RoboColors.bgFocusCoral : RoboColors.bgSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isCurrent ? RoboColors.coral : RoboColors.borderSubtle,
                          width: isCurrent ? 1.6 : 1,
                        ),
                      ),
                      child: Text(
                        hasChar ? _otp[idx] : '',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 22),
                GestureDetector(
                  onTap: _resend,
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(color: RoboColors.textSecondary, fontSize: 13.5),
                      children: [
                        const TextSpan(text: 'Resend code in '),
                        TextSpan(
                          text: '$_secondsLeft s',
                          style: const TextStyle(
                            color: RoboColors.coral,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                CoralPillButton(
                  label: 'Verify',
                  isLoading: _verifying,
                  onPressed: _otp.length == 4 ? _verify : null,
                ),
                const SizedBox(height: 16),
                DarkNumericKeypad(
                  onDigit: (d) {
                    if (_otp.length < 4) setState(() => _otp += d);
                  },
                  onBackspace: () {
                    if (_otp.isNotEmpty) {
                      setState(() => _otp = _otp.substring(0, _otp.length - 1));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CreateNewPasswordScreen extends StatefulWidget {
  final String email;
  final String resetToken;

  const CreateNewPasswordScreen({
    super.key,
    required this.email,
    required this.resetToken,
  });

  @override
  State<CreateNewPasswordScreen> createState() => _CreateNewPasswordScreenState();
}

class _CreateNewPasswordScreenState extends State<CreateNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _apiClient = ApiClient();

  bool _rememberMe = true;
  bool _saving = false;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final res = await _apiClient.resetPassword(
      email: widget.email,
      resetToken: widget.resetToken,
      newPassword: _passCtrl.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (res.success) {
      await showCongratulationsModal(
        context,
        title: 'Congratulations!',
        message: 'Your password has been updated securely. Returning to Login.',
        onComplete: () {
          if (!mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        },
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.errorMessage ?? 'Could not reset password')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Create New Password')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 164,
                      height: 164,
                      decoration: const BoxDecoration(
                        color: RoboColors.bgSurface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_user_outlined,
                        size: 80,
                        color: RoboColors.coral,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Create Your New Password',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  DarkIconInput(
                    controller: _passCtrl,
                    hintText: 'New Password',
                    prefixIcon: Icons.lock_rounded,
                    isPassword: true,
                    validator: (v) {
                      if (v == null || v.length < 8) return 'Min 8 characters';
                      if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
                        return 'Include letters and numbers';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  DarkIconInput(
                    controller: _confirmCtrl,
                    hintText: 'Confirm Password',
                    prefixIcon: Icons.lock_rounded,
                    isPassword: true,
                    validator: (v) =>
                        v != _passCtrl.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 14),
                  Center(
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
                        const Text('Remember me', style: TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  CoralPillButton(
                    label: 'Continue',
                    isLoading: _saving,
                    onPressed: _submit,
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
