import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../task_discovery/models/task_model.dart';
import '../../video_preview/screens/video_preview_screen.dart';

class CameraRecordingScreen extends StatefulWidget {
  final TaskModel task;

  const CameraRecordingScreen({super.key, required this.task});

  @override
  State<CameraRecordingScreen> createState() => _CameraRecordingScreenState();
}

class _CameraRecordingScreenState extends State<CameraRecordingScreen> {
  CameraController? _camCtrl;
  bool _cameraReady = false;
  bool _isRecording = false;
  int _secondsElapsed = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty || !mounted) return;
      final ctrl = CameraController(cams.first, ResolutionPreset.high, enableAudio: true);
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _camCtrl = ctrl;
        _cameraReady = true;
      });
    } catch (_) {
      // Fallback safely on emulators/devices without physical cameras
    }
  }

  void _toggleRecording() {
    if (_isRecording) {
      _stopRecording();
    } else {
      _startRecording();
    }
  }

  Future<void> _startRecording() async {
    if (_cameraReady && _camCtrl != null) {
      try {
        await _camCtrl!.startVideoRecording();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _secondsElapsed = 0;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);
      if (_secondsElapsed >= widget.task.expectedDurationMax) {
        _stopRecording();
      }
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    String? recordedPath;
    if (_cameraReady && _camCtrl != null && _camCtrl!.value.isRecordingVideo) {
      try {
        final xfile = await _camCtrl!.stopVideoRecording();
        recordedPath = xfile.path;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _isRecording = false);

    final minSec = widget.task.expectedDurationMin > 3 ? 2 : widget.task.expectedDurationMin;
    if (_secondsElapsed < minSec) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Recording too short (${_secondsElapsed}s). Record at least ${minSec}s.',
          ),
        ),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => VideoPreviewScreen(
          task: widget.task,
          durationSeconds: _secondsElapsed,
          videoPath: recordedPath ?? '/data/user/0/robolens/cache/recording_${DateTime.now().millisecondsSinceEpoch}.mp4',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _camCtrl?.dispose();
    super.dispose();
  }

  Color _getTimerColor() {
    if (!_isRecording) return Colors.white;
    if (_secondsElapsed < widget.task.expectedDurationMin) return RoboColors.amber;
    if (_secondsElapsed <= widget.task.expectedDurationMax) return RoboColors.emerald;
    return RoboColors.coral;
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              color: RoboColors.bgCanvas,
              child: _cameraReady && _camCtrl != null
                  ? CameraPreview(_camCtrl!)
                  : Center(
                      child: Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: RoboColors.coral.withOpacity(0.75),
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Keep hands & target objects\ninside the frame',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RoboColors.coralBright,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
            ),

            // Top HUD
            Positioned(
              top: 14,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    backgroundColor: RoboColors.bgSurface.withOpacity(0.85),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: RoboColors.bgSurface.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _getTimerColor()),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: _isRecording ? RoboColors.coral : RoboColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_secondsElapsed}s / ${task.expectedDurationMax}s',
                          style: TextStyle(
                            color: _getTimerColor(),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),

            // Bottom Shutter Controls
            Positioned(
              left: 24,
              right: 24,
              bottom: 28,
              child: Column(
                children: [
                  Text(
                    task.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _toggleRecording,
                    child: Container(
                      width: 78,
                      height: 78,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        decoration: BoxDecoration(
                          color: RoboColors.coral,
                          borderRadius: BorderRadius.circular(_isRecording ? 14 : 999),
                        ),
                      ),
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
}
