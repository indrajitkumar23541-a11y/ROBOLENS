import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../recording/screens/camera_recording_screen.dart';
import '../../task_discovery/models/task_model.dart';
import '../../upload_manager/screens/upload_progress_sheet.dart';

class VideoPreviewScreen extends StatefulWidget {
  final TaskModel task;
  final int durationSeconds;
  final String videoPath;

  const VideoPreviewScreen({
    super.key,
    required this.task,
    required this.durationSeconds,
    required this.videoPath,
  });

  @override
  State<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends State<VideoPreviewScreen> {
  bool _consentAgreed = true;

  void _startUpload() {
    if (!_consentAgreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Explicit consent agreement is required to submit recording.'),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => UploadProgressSheet(
        task: widget.task,
        videoPath: widget.videoPath,
        durationSeconds: widget.durationSeconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Preview Demonstration'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ResponsiveFrame(
          tabletMaxWidth: 640,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: RoboColors.bgSurface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: RoboColors.borderSubtle),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: const BoxDecoration(
                                color: RoboColors.coralSoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                size: 52,
                                color: RoboColors.coral,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Recording Duration: ${widget.durationSeconds} seconds',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.task.title,
                              style: const TextStyle(color: RoboColors.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                        Positioned(
                          bottom: 14,
                          right: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: RoboColors.bgCanvas.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '1080p · 30 FPS · H.264',
                              style: TextStyle(color: RoboColors.textSecondary, fontSize: 11),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RoboColors.bgSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: RoboColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Switch(
                        value: _consentAgreed,
                        activeColor: RoboColors.coral,
                        onChanged: (val) => setState(() => _consentAgreed = val),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'I confirm this demonstration was recorded by me and grant license for Physical AI training (ROBOLENS Policy v1.0).',
                          style: TextStyle(fontSize: 12.5, color: RoboColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: SecondaryPillButton(
                        label: 'Retake',
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CameraRecordingScreen(task: widget.task),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoralPillButton(
                        label: 'Submit & Upload',
                        onPressed: _consentAgreed ? _startUpload : null,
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
