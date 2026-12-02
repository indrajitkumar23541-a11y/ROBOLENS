import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../recording/screens/camera_recording_screen.dart';
import '../../task_discovery/models/task_model.dart';

class TaskDetailScreen extends StatefulWidget {
  final TaskModel task;

  const TaskDetailScreen({super.key, required this.task});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _apiClient = ApiClient();
  bool _isCheckingEligibility = true;
  bool _isEligible = true;
  String? _eligibilityReason;

  @override
  void initState() {
    super.initState();
    _checkEligibility();
  }

  Future<void> _checkEligibility() async {
    final res = await _apiClient.checkTaskEligibility(widget.task.id);
    if (mounted) {
      setState(() {
        _isCheckingEligibility = false;
        if (res.success && res.data != null) {
          _isEligible = res.data!['eligible'] ?? true;
          _eligibilityReason = res.data!['reason'];
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: Text(task.title)),
      body: SafeArea(
        child: ResponsiveFrame(
          tabletMaxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RoboColors.bgSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: RoboColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: RoboColors.coralSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            task.category.toUpperCase().replaceAll('_', ' '),
                            style: const TextStyle(
                              color: RoboColors.coralBright,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        Text(
                          '₹${task.rewardAmount.toInt()}',
                          style: const TextStyle(
                            color: RoboColors.emerald,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      task.title,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      task.description,
                      style: const TextStyle(
                        color: RoboColors.textSecondary,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    const Divider(height: 24, color: RoboColors.borderSubtle),
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 17, color: RoboColors.coral),
                        const SizedBox(width: 8),
                        Text(
                          'Target Duration: ${task.expectedDurationMin}s – ${task.expectedDurationMax}s',
                          style: const TextStyle(color: RoboColors.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (!_isCheckingEligibility && !_isEligible)
                Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RoboColors.coralSoft,
                    border: Border.all(color: RoboColors.coral),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: RoboColors.coral),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _eligibilityReason ?? 'Task quota reached.',
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),

              const Text(
                'Recording Guidelines & Instructions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RoboColors.bgSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: RoboColors.borderSubtle),
                ),
                child: Text(
                  task.instructionsMd.isNotEmpty
                      ? task.instructionsMd
                      : '• Ensure stable, clear lighting.\n• Keep hands and target objects within the camera frame.\n• Complete action steadily without abrupt jerks.',
                  style: const TextStyle(
                    color: RoboColors.textSecondary,
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              CoralPillButton(
                label: 'Start Recording Session',
                icon: Icons.videocam_rounded,
                onPressed: _isEligible
                    ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CameraRecordingScreen(task: task),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
