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
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  bool _cameraReady = false;
  bool _isRecording = false;
  int _secondsElapsed = 0;
  int _selectedDurationMax = 15;
  String _speedLabel = '1x';
  String _filterPreset = 'original';
  bool _motionAiEnabled = true;
  bool _guideVisible = true;
  String _soundLabel = 'Add sound';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _selectedDurationMax = widget.task.expectedDurationMax > 0
        ? widget.task.expectedDurationMax
        : 60;
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty || !mounted) return;
      _cameras = cams;
      final ctrl = CameraController(
        cams[_cameraIndex % cams.length],
        ResolutionPreset.high,
        enableAudio: true,
      );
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

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only 1 camera detected on device')),
      );
      return;
    }
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _camCtrl?.dispose();
    setState(() => _cameraReady = false);
    await _initCamera();
  }

  void _cycleSpeed() {
    const speeds = ['0.5x', '1x', '2x'];
    final next = (speeds.indexOf(_speedLabel) + 1) % speeds.length;
    setState(() => _speedLabel = speeds[next]);
  }

  void _pickSoundSheet() {
    final tracks = [
      'Original Sound · ROBOLENS',
      'Neon Pulse Beat',
      'Lo-Fi Chill Groove',
      'Cyber Synth Drive',
      'Acoustic Sunbeam',
      'Trap Bass Drop',
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: RoboColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Select Audio Track',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            ...tracks.map(
              (t) => ListTile(
                leading: const Icon(Icons.music_note_rounded, color: RoboColors.coral),
                title: Text(t),
                onTap: () {
                  setState(() => _soundLabel = t);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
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
      if (_secondsElapsed >= _selectedDurationMax) {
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
          initialMusicTitle: _soundLabel == 'Add sound' ? 'Original Sound · ROBOLENS' : _soundLabel,
          initialFilterPreset: _filterPreset,
          initialSpeed: _speedLabel,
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
    if (_secondsElapsed <= _selectedDurationMax) return RoboColors.emerald;
    return RoboColors.coral;
  }

  Widget _camToolBtn({
    required IconData icon,
    required String label,
    Color iconColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: RoboColors.bgSurface.withOpacity(0.82),
                shape: BoxShape.circle,
                border: Border.all(color: RoboColors.borderSubtle),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sideSquareBtn({
    required IconData icon,
    required String label,
    Color accent = Colors.white,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: RoboColors.bgSurface.withOpacity(0.9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RoboColors.borderSubtle),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: RoboColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              color: RoboColors.bgCanvas,
              child: _cameraReady && _camCtrl != null
                  ? CameraPreview(_camCtrl!)
                  : _guideVisible
                      ? Center(
                          child: Container(
                            width: 260,
                            height: 260,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: RoboColors.coral.withOpacity(0.75),
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Keep hands & target objects\ninside frame (${task.title})',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: RoboColors.coralBright,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
            ),

            // Top HUD: X Close + Sound Pill + Timer Badge
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                  ),
                  GestureDetector(
                    onTap: _pickSoundSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: RoboColors.bgSurface.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: RoboColors.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.music_note_rounded, color: Colors.white, size: 15),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 140),
                            child: Text(
                              _soundLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: RoboColors.bgSurface.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _getTimerColor()),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _isRecording ? RoboColors.coral : RoboColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_secondsElapsed}s / ${_selectedDurationMax}s',
                          style: TextStyle(
                            color: _getTimerColor(),
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Right Vertical Tool Stack (Flip, Speed, Motion AI, Guide)
            Positioned(
              top: 76,
              right: 12,
              child: Column(
                children: [
                  _camToolBtn(
                    icon: Icons.cameraswitch_rounded,
                    label: 'Flip',
                    onTap: _flipCamera,
                  ),
                  _camToolBtn(
                    icon: Icons.speed_rounded,
                    label: _speedLabel,
                    onTap: _cycleSpeed,
                  ),
                  _camToolBtn(
                    icon: Icons.auto_fix_high_rounded,
                    label: _filterPreset == 'original' ? 'Filters' : _filterPreset,
                    iconColor: _filterPreset == 'original' ? Colors.white : RoboColors.coralBright,
                    onTap: () {
                      const filters = ['original', 'vivid', 'warm', 'coral', 'mono', 'cinema', 'cool'];
                      final next = (filters.indexOf(_filterPreset) + 1) % filters.length;
                      setState(() => _filterPreset = filters[next]);
                    },
                  ),
                  _camToolBtn(
                    icon: Icons.precision_manufacturing_rounded,
                    label: _motionAiEnabled ? 'Motion On' : 'Motion Off',
                    iconColor: _motionAiEnabled ? RoboColors.emerald : RoboColors.textMuted,
                    onTap: () => setState(() => _motionAiEnabled = !_motionAiEnabled),
                  ),
                  _camToolBtn(
                    icon: Icons.grid_goldenratio_rounded,
                    label: 'Guide',
                    iconColor: _guideVisible ? RoboColors.coralBright : RoboColors.textMuted,
                    onTap: () => setState(() => _guideVisible = !_guideVisible),
                  ),
                ],
              ),
            ),

            // Bottom Controls: Duration Selector + Effects / Coral Shutter / Upload + Mode
            Positioned(
              left: 20,
              right: 20,
              bottom: 22,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final opt in [
                        (label: '3m', sec: 180),
                        (label: '60s', sec: 60),
                        (label: '15s', sec: 15),
                      ])
                        GestureDetector(
                          onTap: () => setState(() => _selectedDurationMax = opt.sec),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: _selectedDurationMax == opt.sec
                                  ? Colors.white.withOpacity(0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              opt.label,
                              style: TextStyle(
                                color: _selectedDurationMax == opt.sec
                                    ? Colors.white
                                    : RoboColors.textMuted,
                                fontSize: 12,
                                fontWeight: _selectedDurationMax == opt.sec
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _sideSquareBtn(
                        icon: Icons.auto_awesome_rounded,
                        label: 'Effects',
                        accent: _motionAiEnabled ? RoboColors.emerald : Colors.white,
                        onTap: () => setState(() => _motionAiEnabled = !_motionAiEnabled),
                      ),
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
                      _sideSquareBtn(
                        icon: Icons.photo_library_rounded,
                        label: 'Upload',
                        accent: RoboColors.coralBright,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Use the + Gallery Studio in Web/Upload flow to pick a file'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Camera   ·   Video',
                    style: TextStyle(
                      color: RoboColors.textSecondary,
                      fontSize: 11.5,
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
}
