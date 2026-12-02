import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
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
  final _captionCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController(text: '#robotics #motion');
  VideoPlayerController? _previewCtrl;
  bool _consentAgreed = true;
  bool _captureMotionForRobots = true;

  @override
  void initState() {
    super.initState();
    _captionCtrl.text = widget.task.title;
    _initPreviewVideo();
  }

  Future<void> _initPreviewVideo() async {
    if (kIsWeb) return;
    final f = File(widget.videoPath);
    if (!await f.exists()) return;
    final ctrl = VideoPlayerController.file(f);
    try {
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.play();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() => _previewCtrl = ctrl);
    } catch (_) {
      await ctrl.dispose();
    }
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    _tagsCtrl.dispose();
    _previewCtrl?.dispose();
    super.dispose();
  }

  void _startUpload() {
    if (!_consentAgreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Explicit consent agreement is required to submit recording.'),
        ),
      );
      return;
    }
    _previewCtrl?.pause();

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => UploadProgressSheet(
        task: widget.task,
        videoPath: widget.videoPath,
        durationSeconds: widget.durationSeconds,
        caption: _captionCtrl.text.trim().isNotEmpty ? _captionCtrl.text.trim() : widget.task.title,
        hashtags: _tagsCtrl.text.trim(),
        captureMotionForRobots: _captureMotionForRobots,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Post Motion Reel'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ResponsiveFrame(
          tabletMaxWidth: 640,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  height: 240,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: RoboColors.bgSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: RoboColors.borderSubtle),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_previewCtrl != null && _previewCtrl!.value.isInitialized)
                        AspectRatio(
                          aspectRatio: _previewCtrl!.value.aspectRatio,
                          child: VideoPlayer(_previewCtrl!),
                        )
                      else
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
                                size: 46,
                                color: RoboColors.coral,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Captured: ${widget.durationSeconds}s',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: RoboColors.bgCanvas.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${widget.durationSeconds}s · Robot Motion AI Ready',
                            style: const TextStyle(color: RoboColors.emerald, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _captionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reel Caption',
                    hintText: 'Describe the manipulation or action...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Hashtags',
                    hintText: '#robotics #motion',
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: RoboColors.bgSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RoboColors.borderSubtle),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Switch(
                            value: _captureMotionForRobots,
                            activeColor: RoboColors.emerald,
                            onChanged: (val) => setState(() => _captureMotionForRobots = val),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Extract body & hand trajectory for Robot Training (OpenCV/MediaPipe)',
                              style: TextStyle(fontSize: 12, color: RoboColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: RoboColors.borderSubtle, height: 12),
                      Row(
                        children: [
                          Switch(
                            value: _consentAgreed,
                            activeColor: RoboColors.coral,
                            onChanged: (val) => setState(() => _consentAgreed = val),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'I confirm this video is mine and allow Physical AI training (Policy v1.0).',
                              style: TextStyle(fontSize: 12, color: RoboColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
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
                        label: 'Post Reel',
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
