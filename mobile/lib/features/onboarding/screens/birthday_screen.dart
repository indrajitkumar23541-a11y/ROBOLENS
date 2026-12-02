import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import 'fill_profile_screen.dart';

class BirthdayScreen extends StatefulWidget {
  final String? userEmail;

  const BirthdayScreen({super.key, this.userEmail});

  @override
  State<BirthdayScreen> createState() => _BirthdayScreenState();
}

class _BirthdayScreenState extends State<BirthdayScreen> {
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  int _monthIdx = 11; // Dec
  int _day = 27;
  int _year = 1998;

  late final FixedExtentScrollController _monthCtrl;
  late final FixedExtentScrollController _dayCtrl;
  late final FixedExtentScrollController _yearCtrl;

  @override
  void initState() {
    super.initState();
    _monthCtrl = FixedExtentScrollController(initialItem: _monthIdx);
    _dayCtrl = FixedExtentScrollController(initialItem: _day - 1);
    _yearCtrl = FixedExtentScrollController(initialItem: _year - 1960);
  }

  @override
  void dispose() {
    _monthCtrl.dispose();
    _dayCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  Future<void> _next({bool skip = false}) async {
    final now = DateTime.now();
    final age = now.year - _year;
    if (!skip && age < 18) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contributors must be at least 18 years old for data consent compliance.'),
        ),
      );
      return;
    }

    if (!skip) {
      final formatted = '${_months[_monthIdx]} $_day, $_year';
      await TokenStorage.saveProfileExtras(birthday: formatted);
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FillProfileScreen(userEmail: widget.userEmail),
      ),
    );
  }

  Widget _wheelColumn({
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) labelBuilder,
    required ValueChanged<int> onChanged,
  }) {
    return Expanded(
      child: SizedBox(
        height: 170,
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: 46,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: onChanged,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: count,
            builder: (context, index) {
              return Center(
                child: Text(
                  labelBuilder(index),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formattedPreview = '${_months[_monthIdx]} $_day, $_year';

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('When is Your Birthday?')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your birthday is used only to verify 18+ contributor consent eligibility.',
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: const BoxDecoration(
                      color: RoboColors.bgSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cake_rounded,
                      size: 72,
                      color: RoboColors.coral,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: RoboColors.bgSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RoboColors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formattedPreview,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const Icon(Icons.calendar_today_rounded, color: RoboColors.coral, size: 18),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: RoboColors.bgFocusCoral,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: RoboColors.coral.withOpacity(0.5)),
                        ),
                      ),
                      Row(
                        children: [
                          _wheelColumn(
                            controller: _monthCtrl,
                            count: _months.length,
                            labelBuilder: (i) => _months[i],
                            onChanged: (i) => setState(() => _monthIdx = i),
                          ),
                          _wheelColumn(
                            controller: _dayCtrl,
                            count: 31,
                            labelBuilder: (i) => '${i + 1}',
                            onChanged: (i) => setState(() => _day = i + 1),
                          ),
                          _wheelColumn(
                            controller: _yearCtrl,
                            count: 55,
                            labelBuilder: (i) => '${1960 + i}',
                            onChanged: (i) => setState(() => _year = 1960 + i),
                          ),
                        ],
                      ),
                    ],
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
