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
  final String initialMusicTitle;
  final String initialFilterPreset;
  final String initialSpeed;

  const VideoPreviewScreen({
    super.key,
    required this.task,
    required this.durationSeconds,
    required this.videoPath,
    this.initialMusicTitle = 'Original Sound · ROBOLENS',
    this.initialFilterPreset = 'original',
    this.initialSpeed = '1x',
  });

  @override
  State<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends State<VideoPreviewScreen> {
  final _captionCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController(text: '#viral #robolens');
  VideoPlayerController? _previewCtrl;
  bool _consentAgreed = true;
  bool _captureMotionForRobots = true;
  bool _allowComments = true;
  late String _musicTitle;
  late String _filterPreset;
  late String _speed;
  String _visibility = 'everyone';
  int _coverTimeMs = 0;

  static const _filters = [
    (id: 'original', label: 'Original'),
    (id: 'vivid', label: 'Vivid'),
    (id: 'warm', label: 'Warm'),
    (id: 'coral', label: 'Cyber Coral'),
    (id: 'mono', label: 'Mono'),
    (id: 'cinema', label: 'Cinema'),
    (id: 'cool', label: 'Cool'),
  ];

  static const _tracks = [
    'Original Sound · ROBOLENS',
    'Neon Pulse Beat',
    'Lo-Fi Chill Groove',
    'Cyber Synth Drive',
    'Acoustic Sunbeam',
    'Trap Bass Drop',
  ];

  @override
  void initState() {
    super.initState();
    _captionCtrl.text = widget.task.title;
    _musicTitle = widget.initialMusicTitle;
    _filterPreset = widget.initialFilterPreset;
    _speed = widget.initialSpeed;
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
        musicTitle: _musicTitle,
        filterPreset: _filterPreset,
        visibility: _visibility,
        allowComments: _allowComments,
        speed: _speed,
        coverTimeMs: _coverTimeMs,
        captureMotionForRobots: _captureMotionForRobots,
      ),
    );
  }

  void _openSoundSheet() {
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
              child: Text('Select Song / Sound', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            ..._tracks.map(
              (t) => ListTile(
                leading: const Icon(Icons.music_note_rounded, color: RoboColors.coral),
                title: Text(t),
                trailing: _musicTitle == t ? const Icon(Icons.check_rounded, color: RoboColors.coral) : null,
                onTap: () {
                  setState(() => _musicTitle = t);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  ColorFilter? _buildColorFilter() {
    switch (_filterPreset) {
      case 'warm':
        return ColorFilter.mode(Colors.orange.withOpacity(0.16), BlendMode.softLight);
      case 'coral':
        return ColorFilter.mode(RoboColors.coral.withOpacity(0.18), BlendMode.softLight);
      case 'cool':
        return ColorFilter.mode(Colors.cyanAccent.withOpacity(0.14), BlendMode.softLight);
      case 'mono':
        return const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      default:
        return null;
    }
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
                        Builder(
                          builder: (_) {
                            final cf = _buildColorFilter();
                            final player = AspectRatio(
                              aspectRatio: _previewCtrl!.value.aspectRatio,
                              child: VideoPlayer(_previewCtrl!),
                            );
                            return cf != null
                                ? ColorFiltered(colorFilter: cf, child: player)
                                : player;
                          },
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
                const SizedBox(height: 12),
                // Filters Row
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final f = _filters[idx];
                      final active = _filterPreset == f.id;
                      return GestureDetector(
                        onTap: () => setState(() => _filterPreset = f.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: active ? RoboColors.coral : RoboColors.bgSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: active ? RoboColors.coral : RoboColors.borderSubtle,
                            ),
                          ),
                          child: Text(
                            f.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : RoboColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                // Cover Frame Scrubber
                Slider(
                  value: _coverTimeMs.toDouble().clamp(0, (widget.durationSeconds * 1000).toDouble().clamp(1000, 180000)),
                  min: 0,
                  max: (widget.durationSeconds * 1000).toDouble().clamp(1000, 180000),
                  activeColor: RoboColors.coral,
                  onChanged: (v) => setState(() => _coverTimeMs = v.round()),
                ),
                TextField(
                  controller: _captionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Caption (#hashtags, @mentions)',
                    hintText: 'Write a catchy caption...',
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['#viral', '#trending', '#fyp', '#robotics', '@robolens_lab'].map((chip) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(chip, style: const TextStyle(fontSize: 11, color: RoboColors.coralBright)),
                          backgroundColor: RoboColors.bgSurface,
                          onPressed: () {
                            if (!_captionCtrl.text.contains(chip)) {
                              setState(() {
                                _captionCtrl.text = '${_captionCtrl.text.trim()} $chip'.trim();
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Hashtags',
                    hintText: '#viral #robolens',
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
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.music_note_rounded, color: RoboColors.coral),
                        title: const Text('Sound / Song', style: TextStyle(fontSize: 13)),
                        trailing: Text(
                          _musicTitle,
                          style: const TextStyle(color: RoboColors.coralBright, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        onTap: _openSoundSheet,
                      ),
                      const Divider(color: RoboColors.borderSubtle, height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Who can watch', style: TextStyle(fontSize: 12.5, color: RoboColors.textSecondary)),
                          DropdownButton<String>(
                            value: _visibility,
                            dropdownColor: RoboColors.bgSurface,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(value: 'everyone', child: Text('Everyone')),
                              DropdownMenuItem(value: 'followers', child: Text('Followers')),
                              DropdownMenuItem(value: 'only_me', child: Text('Only me')),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _visibility = v);
                            },
                          ),
                        ],
                      ),
                      const Divider(color: RoboColors.borderSubtle, height: 8),
                      Row(
                        children: [
                          Switch(
                            value: _allowComments,
                            activeColor: RoboColors.coral,
                            onChanged: (val) => setState(() => _allowComments = val),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Allow comments',
                              style: TextStyle(fontSize: 12, color: RoboColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: RoboColors.borderSubtle, height: 8),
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
                              'Extract body & hand trajectory (Robot Telemetry)',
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
                              'I confirm this video is mine and allow publishing (Policy v1.0).',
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
