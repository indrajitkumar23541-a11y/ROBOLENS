import 'package:flutter/material.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import 'tell_us_about_yourself_screen.dart';

class ChooseInterestScreen extends StatefulWidget {
  final String? userEmail;
  final bool standaloneEdit;

  const ChooseInterestScreen({
    super.key,
    this.userEmail,
    this.standaloneEdit = false,
  });

  @override
  State<ChooseInterestScreen> createState() => _ChooseInterestScreenState();
}

class _ChooseInterestScreenState extends State<ChooseInterestScreen> {
  static const List<Map<String, String>> _topics = [
    {'key': 'tabletop_manipulation', 'label': 'Tabletop Pick & Place'},
    {'key': 'household_manipulation', 'label': 'Kitchen & Drawer'},
    {'key': 'precision_assembly', 'label': 'Precision Assembly'},
    {'key': 'human_robot_collaboration', 'label': 'Tool Handover'},
    {'key': 'deformable_object_manipulation', 'label': 'Deformable Cables'},
    {'key': 'bimanual_tasks', 'label': 'Bimanual Tasks'},
    {'key': 'cloth_folding', 'label': 'Cloth Folding'},
    {'key': 'door_articulation', 'label': 'Doors & Hinges'},
    {'key': 'pouring_liquids', 'label': 'Pouring & Liquids'},
    {'key': 'object_sorting', 'label': 'Object Sorting'},
    {'key': 'warehouse_packing', 'label': 'Packing & Kitting'},
    {'key': 'egocentric_rgb', 'label': 'Egocentric RGB'},
  ];

  final Set<String> _selected = {'tabletop_manipulation', 'precision_assembly'};

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await TokenStorage.getInterests();
    if (saved.isNotEmpty && mounted) {
      setState(() {
        _selected
          ..clear()
          ..addAll(saved);
      });
    }
  }

  Future<void> _saveAndNext({bool skip = false}) async {
    if (!skip) {
      await TokenStorage.saveInterests(_selected.toList());
    }
    if (!mounted) return;
    if (widget.standaloneEdit) {
      Navigator.of(context).pop(true);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TellUsAboutYourselfScreen(userEmail: widget.userEmail),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Choose Your Interest'),
      ),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose your robotics domains and get personalized recording tasks & datasets.',
                  style: TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Expanded(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 12,
                      children: _topics.map((topic) {
                        final key = topic['key']!;
                        final label = topic['label']!;
                        final isSelected = _selected.contains(key);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selected.remove(key);
                              } else {
                                _selected.add(key);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                            decoration: BoxDecoration(
                              color: isSelected ? RoboColors.coral : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: RoboColors.coral,
                                width: 1.6,
                              ),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                color: isSelected ? Colors.white : RoboColors.coral,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryPillButton(
                        label: 'Skip',
                        onPressed: () => _saveAndNext(skip: true),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoralPillButton(
                        label: 'Continue',
                        onPressed: () => _saveAndNext(),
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
