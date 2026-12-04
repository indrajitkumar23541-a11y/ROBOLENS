import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../recording/screens/camera_recording_screen.dart';
import '../../task_discovery/models/task_model.dart';
import '../models/reel_model.dart';

class VerticalFeedScreen extends StatefulWidget {
  const VerticalFeedScreen({super.key});

  @override
  State<VerticalFeedScreen> createState() => _VerticalFeedScreenState();
}

class _VerticalFeedScreenState extends State<VerticalFeedScreen>
    with SingleTickerProviderStateMixin {
  final _apiClient = ApiClient();
  final PageController _pageCtrl = PageController();
  late final AnimationController _simCtrl;

  String _activeTab = 'For You';
  bool _muted = true;
  List<TaskModel> _tasks = [];
  List<ReelModel> _reels = [];
  final Set<int> _likedIndices = {};
  final Set<int> _bookmarkedIndices = {};
  final Set<int> _followedIndices = {};
  final Map<int, List<Map<String, dynamic>>> _localComments = {};

  @override
  void initState() {
    super.initState();
    _simCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _loadFeed();
  }

  @override
  void dispose() {
    _simCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFeed() async {
    final tabKey = _activeTab == 'Following' ? 'following' : 'for_you';
    final reelRes = await _apiClient.getReelsFeed(tab: tabKey);
    final res = await _apiClient.getTasks();
    if (!mounted) return;
    if (reelRes.success && reelRes.data != null) {
      setState(() => _reels = reelRes.data!);
    }
    if (res.success && res.data != null && res.data!.isNotEmpty) {
      setState(() => _tasks = res.data!);
    } else {
      setState(() {
        _tasks = [
          TaskModel(
            id: 'task_cup_manipulation_v1',
            title: 'Tabletop Cup Pick & Place',
            category: 'tabletop_manipulation',
            description: 'Pick a coffee mug, rotate 90°, and place gently inside target tray.',
            instructionsMd: 'Frame 30° from above. Grasp firmly.',
            expectedDurationMin: 8,
            expectedDurationMax: 35,
            rewardAmount: 150,
            status: 'ACTIVE',
            version: 1,
          ),
          TaskModel(
            id: 'task_drawer_storage_v1',
            title: 'Cabinet Drawer Pull & Storage',
            category: 'household_manipulation',
            description: 'Pull drawer open smoothly, insert household object, and close.',
            instructionsMd: 'Keep drawer handle visible.',
            expectedDurationMin: 10,
            expectedDurationMax: 45,
            rewardAmount: 200,
            status: 'ACTIVE',
            version: 1,
          ),
          TaskModel(
            id: 'task_peg_alignment_v1',
            title: 'Peg-in-Hole Precision Alignment',
            category: 'precision_assembly',
            description: 'Align cylindrical peg perpendicular to receptacle and insert.',
            instructionsMd: 'Macro framing on insertion zone.',
            expectedDurationMin: 12,
            expectedDurationMax: 60,
            rewardAmount: 280,
            status: 'ACTIVE',
            version: 1,
          ),
        ];
      });
    }
  }

  void _openCommentsSheet(int index, TaskModel task) {
    final noteCtrl = TextEditingController();
    final existing = _localComments[index] ??
        [
          {
            'author': 'ROBOLENS CV v2',
            'text': 'reach_for_object · 0ms – 2800ms (0.94 confidence)',
            'badge': 'AI_GENERATED',
            'likes': 42,
          },
          {
            'author': 'Lead Reviewer',
            'text': 'grasp_object & transport verified cleanly inside ROI.',
            'badge': 'HUMAN_VERIFIED',
            'likes': 19,
          },
        ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: RoboColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.56,
                child: Column(
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${existing.length} Annotations & Notes',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: RoboColors.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(color: RoboColors.borderSubtle),
                    Expanded(
                      child: ListView.separated(
                        itemCount: existing.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final item = existing[i];
                          final isHuman = item['badge'] == 'HUMAN_VERIFIED';
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: RoboColors.coralSoft,
                                child: Text(
                                  (item['author'] as String)[0],
                                  style: const TextStyle(
                                    color: RoboColors.coral,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          item['author'] as String,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isHuman
                                                ? RoboColors.emerald.withOpacity(0.18)
                                                : RoboColors.violet.withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            item['badge'] as String,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: isHuman
                                                  ? RoboColors.emerald
                                                  : const Color(0xFFD8B4FE),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item['text'] as String,
                                      style: const TextStyle(
                                        color: RoboColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  const Icon(Icons.favorite_rounded,
                                      size: 16, color: RoboColors.coral),
                                  Text(
                                    '${item['likes']}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: RoboColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: noteCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: 'Add action note for ${task.title}...',
                              hintStyle: const TextStyle(color: RoboColors.textMuted),
                              filled: true,
                              fillColor: RoboColors.bgCanvas,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: () {
                            final txt = noteCtrl.text.trim();
                            if (txt.isEmpty) return;
                            setSheetState(() {
                              existing.add({
                                'author': 'You',
                                'text': txt,
                                'badge': 'HUMAN_VERIFIED',
                                'likes': 1,
                              });
                              _localComments[index] = existing;
                              noteCtrl.clear();
                            });
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: RoboColors.coral,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSendToSheet(TaskModel task) {
    final destinations = [
      (icon: Icons.inventory_2_rounded, color: RoboColors.coral, label: 'LeRobot'),
      (icon: Icons.hub_rounded, color: RoboColors.violet, label: 'RLDS'),
      (icon: Icons.code_rounded, color: Colors.lightBlueAccent, label: 'Manifest'),
      (icon: Icons.cloud_download_rounded, color: RoboColors.emerald, label: 'S3 Presign'),
      (icon: Icons.link_rounded, color: RoboColors.amber, label: 'Copy Link'),
      (icon: Icons.flag_outlined, color: RoboColors.coralBright, label: 'Report Issue'),
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: RoboColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Send & Export to',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 18,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: destinations.map((d) {
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      if (d.label == 'Report Issue') {
                        _openReportSheet(task);
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Prepared ${d.label} package for "${task.title}"'),
                        ),
                      );
                    },
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: d.color.withOpacity(0.18),
                            child: Icon(d.icon, color: d.color, size: 24),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11.5, color: RoboColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openReportSheet(TaskModel task) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportEpisodeScreen(taskTitle: task.title),
      ),
    );
  }

  Widget _railAction({
    required IconData icon,
    required String label,
    Color iconColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Icon(
              icon,
              color: iconColor,
              size: 31,
              shadows: const [
                Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 2)),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                shadows: [
                  Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMotionInspectorSheet(ReelModel? reel) {
    showModalBottomSheet(
      context: context,
      backgroundColor: RoboColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '🤖 Robot Motion Capture Telemetry',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (reel == null)
              const Text(
                'Record or upload a Reel to inspect OpenCV/MediaPipe kinematic trajectory & robot readiness.',
                style: TextStyle(color: RoboColors.textSecondary, fontSize: 13),
              )
            else ...[
              Text(
                'Readiness: ${reel.robotReadinessScore}% · ${reel.motionFramesCount} frames · ${reel.fps} FPS',
                style: const TextStyle(color: RoboColors.emerald, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              ...reel.motionPhases.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${p.label} (${p.startTimeMs}–${p.endTimeMs}ms)'),
                      Text(
                        '${(p.confidence * 100).round()}%',
                        style: const TextStyle(color: RoboColors.coralBright, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = _reels.isNotEmpty ? _reels.length : _tasks.length;
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: Stack(
        children: [
          if (itemCount == 0)
            const Center(child: CoralDottedSpinner())
          else
            PageView.builder(
              controller: _pageCtrl,
              scrollDirection: Axis.vertical,
              itemCount: itemCount,
              itemBuilder: (context, index) {
                final reel = index < _reels.length ? _reels[index] : null;
                final task = _tasks[index % (_tasks.isEmpty ? 1 : _tasks.length)];
                final liked = reel != null ? reel.isLiked : _likedIndices.contains(index);
                final saved = reel != null ? reel.isSaved : _bookmarkedIndices.contains(index);

                return GestureDetector(
                  onDoubleTap: () async {
                    if (reel != null) {
                      final res = await _apiClient.toggleReelLike(reel.id);
                      if (res.success && res.data != null && mounted) {
                        setState(() {
                          reel.isLiked = res.data!['is_liked'] ?? !reel.isLiked;
                          reel.likesCount = res.data!['likes_count'] ?? reel.likesCount;
                        });
                      }
                    } else {
                      setState(() => _likedIndices.add(index));
                    }
                  },
                  child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (reel != null && reel.videoUrl.isNotEmpty)
                      _ReelVideoPlayer(
                        videoUrl: ApiConstants.resolveMediaUrl(reel.videoUrl),
                        muted: _muted,
                        fallback: AnimatedBuilder(
                          animation: _simCtrl,
                          builder: (_, __) => CustomPaint(
                            painter: _TrajectoryBackgroundPainter(
                              progress: _simCtrl.value,
                              seed: index,
                            ),
                          ),
                        ),
                      )
                    else
                      AnimatedBuilder(
                        animation: _simCtrl,
                        builder: (_, __) => CustomPaint(
                          painter: _TrajectoryBackgroundPainter(
                            progress: _simCtrl.value,
                            seed: index,
                          ),
                        ),
                      ),
                    // Bottom gradient scrim (IgnorePointer so taps pass to _ReelVideoPlayer)
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.55),
                              Colors.transparent,
                              Colors.black.withOpacity(0.85),
                            ],
                            stops: const [0.0, 0.4, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Content overlay (Phone & Tablet responsive)
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 64, 14, 18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reel != null
                                        ? '@${reel.creator.username}'
                                        : '@robolens_${task.category.split('_').first}',
                                    style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    reel != null ? reel.caption : task.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    reel != null
                                        ? (reel.hashtags.isNotEmpty
                                            ? reel.hashtags.map((h) => '#$h').join(' ')
                                            : '#viral #robolens')
                                        : task.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: RoboColors.coralBright,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => CameraRecordingScreen(task: task),
                                        ),
                                      );
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.music_note_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            reel != null
                                                ? reel.musicTitle
                                                : 'Original Sound · ROBOLENS',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                // Creator Avatar + overlapping Coral + Follow badge
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.bottomCenter,
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: RoboColors.bgSurface,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          reel != null && reel.creator.username.isNotEmpty
                                              ? reel.creator.username[0].toUpperCase()
                                              : 'R',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: -8,
                                        child: GestureDetector(
                                          onTap: () async {
                                            if (reel != null) {
                                              final res = await _apiClient.toggleFollowCreator(
                                                reel.creator.userId,
                                              );
                                              if (res.success && res.data != null && mounted) {
                                                setState(() {
                                                  reel.creator.isFollowing =
                                                      res.data!['is_following'] ??
                                                          !reel.creator.isFollowing;
                                                });
                                              }
                                            } else {
                                              setState(() {
                                                if (_followedIndices.contains(index)) {
                                                  _followedIndices.remove(index);
                                                } else {
                                                  _followedIndices.add(index);
                                                }
                                              });
                                            }
                                          },
                                          child: Container(
                                            width: 22,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              color: (reel?.creator.isFollowing ??
                                                      _followedIndices.contains(index))
                                                  ? RoboColors.emerald
                                                  : RoboColors.coral,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: RoboColors.bgCanvas,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: Icon(
                                              (reel?.creator.isFollowing ??
                                                      _followedIndices.contains(index))
                                                  ? Icons.check_rounded
                                                  : Icons.add_rounded,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _railAction(
                                  icon: Icons.favorite_rounded,
                                  label: reel != null ? '${reel.likesCount}' : '${248 + index * 14 + (liked ? 1 : 0)}',
                                  iconColor: liked ? RoboColors.coral : Colors.white,
                                  onTap: () async {
                                    if (reel != null) {
                                      final res = await _apiClient.toggleReelLike(reel.id);
                                      if (res.success && res.data != null && mounted) {
                                        setState(() {
                                          reel.isLiked = res.data!['is_liked'] ?? !reel.isLiked;
                                          reel.likesCount = res.data!['likes_count'] ?? reel.likesCount;
                                        });
                                      }
                                    } else {
                                      setState(() {
                                        if (liked) {
                                          _likedIndices.remove(index);
                                        } else {
                                          _likedIndices.add(index);
                                        }
                                      });
                                    }
                                  },
                                ),
                                _railAction(
                                  icon: Icons.chat_bubble_rounded,
                                  label: reel != null ? '${reel.commentsCount}' : '${(_localComments[index]?.length ?? 2)}',
                                  onTap: () => _openCommentsSheet(index, task),
                                ),
                                _railAction(
                                  icon: Icons.bookmark_rounded,
                                  label: reel != null ? '${reel.savesCount}' : (saved ? 'Saved' : 'Save'),
                                  iconColor: saved ? RoboColors.amber : Colors.white,
                                  onTap: () async {
                                    if (reel != null) {
                                      final res = await _apiClient.toggleReelSave(reel.id);
                                      if (res.success && res.data != null && mounted) {
                                        setState(() {
                                          reel.isSaved = res.data!['is_saved'] ?? !reel.isSaved;
                                          reel.savesCount = res.data!['saves_count'] ?? reel.savesCount;
                                        });
                                      }
                                    } else {
                                      setState(() {
                                        if (saved) {
                                          _bookmarkedIndices.remove(index);
                                        } else {
                                          _bookmarkedIndices.add(index);
                                        }
                                      });
                                    }
                                  },
                                ),
                                _railAction(
                                  icon: Icons.forward_rounded,
                                  label: reel != null ? '${reel.sharesCount}' : 'Share',
                                  onTap: () => _openSendToSheet(task),
                                ),
                                const SizedBox(height: 6),
                                // Spinning Vinyl Audio Disc
                                GestureDetector(
                                  onTap: () => _openMotionInspectorSheet(reel),
                                  child: RotationTransition(
                                    turns: _simCtrl,
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const RadialGradient(
                                          colors: [
                                            RoboColors.coral,
                                            RoboColors.bgCanvas,
                                            RoboColors.bgElevated,
                                          ],
                                        ),
                                        border: Border.all(
                                          color: RoboColors.coral.withOpacity(0.65),
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.music_note_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                );
              },
            ),

          // Top Floating Feed Header (Centered "Following | For You" + Sound Button)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['Following', 'For You'].map((tab) {
                      final active = _activeTab == tab;
                      return GestureDetector(
                        onTap: () {
                          setState(() => _activeTab = tab);
                          _loadFeed();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                tab,
                                style: TextStyle(
                                  color: active ? Colors.white : RoboColors.textMuted,
                                  fontSize: 16,
                                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 3,
                                width: active ? 24 : 0,
                                decoration: BoxDecoration(
                                  color: RoboColors.coral,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: RoboColors.bgSurface.withOpacity(0.75),
                        shape: BoxShape.circle,
                        border: Border.all(color: RoboColors.borderSubtle),
                      ),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        onPressed: () => setState(() => _muted = !_muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrajectoryBackgroundPainter extends CustomPainter {
  final double progress;
  final int seed;

  _TrajectoryBackgroundPainter({required this.progress, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF14161B);
    canvas.drawRect(Offset.zero & size, bg);

    // Subtle tabletop grid
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 44) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 44) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Tabletop surface
    final tableRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.1, size.height * 0.44, size.width * 0.8, size.height * 0.28),
      const Radius.circular(24),
    );
    canvas.drawRRect(tableRect, Paint()..color = RoboColors.bgSurface);

    // Target placement zone
    final targetRect = Rect.fromLTWH(size.width * 0.62, size.height * 0.52, 86, 56);
    canvas.drawRect(
      targetRect,
      Paint()
        ..color = RoboColors.emerald.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Animated object trajectory
    final phase = (math.sin((progress + seed * 0.25) * 2 * math.pi) + 1) / 2;
    final objX = size.width * 0.25 + phase * (size.width * 0.42);
    final objY = size.height * 0.56 - math.sin(phase * math.pi) * (size.height * 0.14);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(objX, objY), width: 52, height: 64),
        const Radius.circular(14),
      ),
      Paint()..color = RoboColors.coral,
    );

    canvas.drawRect(
      Rect.fromCenter(center: Offset(objX, objY), width: 78, height: 90),
      Paint()
        ..color = RoboColors.coralBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TrajectoryBackgroundPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class ReportEpisodeScreen extends StatefulWidget {
  final String taskTitle;

  const ReportEpisodeScreen({super.key, required this.taskTitle});

  @override
  State<ReportEpisodeScreen> createState() => _ReportEpisodeScreenState();
}

class _ReportEpisodeScreenState extends State<ReportEpisodeScreen> {
  static const _reasons = [
    'Occluded hand or target object',
    'Motion blur or poor lighting',
    'Incomplete grasp or placement',
    'Camera framing out of bounds',
    'Privacy / PII visible in frame',
    'Wrong task execution',
    'Corrupted or frozen video',
    'Other quality issue',
  ];

  String _selected = _reasons.first;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Report Quality Issue')),
      body: SafeArea(
        child: ResponsiveFrame(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select a reason for "${widget.taskTitle}"',
                  style: const TextStyle(color: RoboColors.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    children: _reasons.map((reason) {
                      return RadioListTile<String>(
                        value: reason,
                        groupValue: _selected,
                        activeColor: RoboColors.coral,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          reason,
                          style: const TextStyle(color: Colors.white, fontSize: 14.5),
                        ),
                        onChanged: (val) {
                          if (val != null) setState(() => _selected = val);
                        },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryPillButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoralPillButton(
                        label: 'Submit',
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Quality report submitted: $_selected')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReelVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final bool muted;
  final Widget fallback;

  const _ReelVideoPlayer({
    required this.videoUrl,
    required this.muted,
    required this.fallback,
  });

  @override
  State<_ReelVideoPlayer> createState() => _ReelVideoPlayerState();
}

class _ReelVideoPlayerState extends State<_ReelVideoPlayer> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _pausedByTap = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(widget.muted ? 0.0 : 1.0);
      await ctrl.play();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _ready = true;
      });
    } catch (_) {
      // Keep fallback canvas cleanly when offline or headless test
    }
  }

  @override
  void didUpdateWidget(covariant _ReelVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.muted != widget.muted) {
      _controller?.setVolume(widget.muted ? 0.0 : 1.0);
    }
    if (oldWidget.videoUrl != widget.videoUrl) {
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _initVideo();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _controller == null || !_controller!.value.isInitialized) {
      return widget.fallback;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_controller!.value.isPlaying) {
          _controller!.pause();
          setState(() => _pausedByTap = true);
        } else {
          _controller!.play();
          setState(() => _pausedByTap = false);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _controller!.value.size.width,
              height: _controller!.value.size.height,
              child: VideoPlayer(_controller!),
            ),
          ),
          if (_pausedByTap)
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 48),
              ),
            ),
        ],
      ),
    );
  }
}
