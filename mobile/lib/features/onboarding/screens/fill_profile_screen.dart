import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../authentication/screens/create_pin_screen.dart';

class FillProfileScreen extends StatefulWidget {
  final String? userEmail;
  final bool standaloneEdit;

  const FillProfileScreen({
    super.key,
    this.userEmail,
    this.standaloneEdit = false,
  });

  @override
  State<FillProfileScreen> createState() => _FillProfileScreenState();
}

class _FillProfileScreenState extends State<FillProfileScreen> {
  final _apiClient = ApiClient();
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _regionCtrl = TextEditingController(text: 'India');

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _emailCtrl.text = widget.userEmail ?? '';
    _fullNameCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _hydrateExisting();
  }

  Future<void> _hydrateExisting() async {
    final profileRes = await _apiClient.getProfile();
    final extras = await TokenStorage.getProfileExtras();
    if (!mounted) return;
    setState(() {
      if (profileRes.success && profileRes.data != null) {
        _fullNameCtrl.text = profileRes.data!['full_name'] ?? _fullNameCtrl.text;
        _emailCtrl.text = profileRes.data!['email'] ?? _emailCtrl.text;
      }
      _usernameCtrl.text = extras['username'] ?? '';
      _phoneCtrl.text = extras['phone'] ?? '';
      _regionCtrl.text = extras['region'] ?? 'India';
    });
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _regionCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndContinue({bool skip = false}) async {
    if (!skip) {
      setState(() => _isSaving = true);
      final name = _fullNameCtrl.text.trim();
      if (name.isNotEmpty) {
        await _apiClient.updateProfile(fullName: name);
      }
      await TokenStorage.saveProfileExtras(
        username: _usernameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        region: _regionCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
    }

    if (widget.standaloneEdit) {
      Navigator.of(context).pop(true);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreatePinScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = _fullNameCtrl.text.trim().isNotEmpty
        ? _fullNameCtrl.text.trim()[0].toUpperCase()
        : 'R';

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Fill Your Profile')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 56,
                      backgroundColor: RoboColors.bgSurface,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: RoboColors.coral,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: RoboColors.coral,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.edit_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),

                DarkIconInput(
                  controller: _fullNameCtrl,
                  hintText: 'Full Name',
                  prefixIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 14),
                DarkIconInput(
                  controller: _usernameCtrl,
                  hintText: 'Username',
                  prefixIcon: Icons.alternate_email_rounded,
                ),
                const SizedBox(height: 14),
                DarkIconInput(
                  controller: _emailCtrl,
                  hintText: 'Email',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),
                DarkIconInput(
                  controller: _phoneCtrl,
                  hintText: 'Phone Number',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 14),
                DarkIconInput(
                  controller: _regionCtrl,
                  hintText: 'Country / Workspace Region',
                  prefixIcon: Icons.public_rounded,
                ),
                const SizedBox(height: 28),

                Row(
                  children: [
                    if (!widget.standaloneEdit) ...[
                      Expanded(
                        child: SecondaryPillButton(
                          label: 'Skip',
                          onPressed: () => _saveAndContinue(skip: true),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: CoralPillButton(
                        label: widget.standaloneEdit ? 'Save Profile' : 'Continue',
                        isLoading: _isSaving,
                        onPressed: () => _saveAndContinue(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
