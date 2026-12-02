import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import 'set_fingerprint_screen.dart';

class CreatePinScreen extends StatefulWidget {
  final bool standaloneEdit;

  const CreatePinScreen({super.key, this.standaloneEdit = false});

  @override
  State<CreatePinScreen> createState() => _CreatePinScreenState();
}

class _CreatePinScreenState extends State<CreatePinScreen> {
  String _pin = '';

  void _onDigit(String digit) {
    if (_pin.length < 4) {
      setState(() => _pin += digit);
    }
  }

  void _onBackspace() {
    if (_pin.isNotEmpty) {
      setState(() => _pin = _pin.substring(0, _pin.length - 1));
    }
  }

  Future<void> _continue() async {
    if (_pin.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a 4-digit security PIN.')),
      );
      return;
    }
    await TokenStorage.savePin(_pin);
    if (!mounted) return;
    if (widget.standaloneEdit) {
      Navigator.of(context).pop(true);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SetFingerprintScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Create New PIN')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              children: [
                const SizedBox(height: 14),
                const Text(
                  'Add a PIN number to make your ROBOLENS contributor account more secure.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(4, (idx) {
                    final filled = idx < _pin.length;
                    final isCurrent = idx == _pin.length;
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
                      child: filled
                          ? Container(
                              width: 14,
                              height: 14,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null,
                    );
                  }),
                ),
                const Spacer(),

                CoralPillButton(
                  label: 'Continue',
                  onPressed: _continue,
                ),
                const SizedBox(height: 18),
                DarkNumericKeypad(
                  onDigit: _onDigit,
                  onBackspace: _onBackspace,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
