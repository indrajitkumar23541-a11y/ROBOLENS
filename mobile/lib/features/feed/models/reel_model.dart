class CreatorSummary {
  final String userId;
  final String username;
  final String? fullName;
  final String? avatarUrl;
  bool isFollowing;

  CreatorSummary({
    required this.userId,
    required this.username,
    this.fullName,
    this.avatarUrl,
    this.isFollowing = false,
  });

  factory CreatorSummary.fromJson(Map<String, dynamic> json) {
    return CreatorSummary(
      userId: json['user_id'] ?? '',
      username: json['username'] ?? 'creator',
      fullName: json['full_name'],
      avatarUrl: json['avatar_url'],
      isFollowing: json['is_following'] ?? false,
    );
  }
}

class MotionPhaseModel {
  final String label;
  final int startTimeMs;
  final int endTimeMs;
  final double confidence;

  MotionPhaseModel({
    required this.label,
    required this.startTimeMs,
    required this.endTimeMs,
    required this.confidence,
  });

  factory MotionPhaseModel.fromJson(Map<String, dynamic> json) {
    return MotionPhaseModel(
      label: json['label'] ?? 'action',
      startTimeMs: (json['start_time_ms'] as num?)?.toInt() ?? 0,
      endTimeMs: (json['end_time_ms'] as num?)?.toInt() ?? 1000,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.85,
    );
  }
}

class ReelModel {
  final String id;
  final CreatorSummary creator;
  final String caption;
  final List<String> hashtags;
  final String musicTitle;
  final String motionCategory;
  final bool captureMotionForRobots;
  final String videoUrl;
  final String? thumbnailUrl;
  final int durationMs;
  final double fps;
  int viewsCount;
  int likesCount;
  int commentsCount;
  int sharesCount;
  int savesCount;
  bool isLiked;
  bool isSaved;
  final String motionStatus;
  final String? trajectoryUrl;
  final int motionFramesCount;
  final double robotReadinessScore;
  final List<MotionPhaseModel> motionPhases;

  ReelModel({
    required this.id,
    required this.creator,
    required this.caption,
    this.hashtags = const [],
    this.musicTitle = 'Original Sound · ROBOLENS',
    this.motionCategory = 'human_manipulation',
    this.captureMotionForRobots = true,
    required this.videoUrl,
    this.thumbnailUrl,
    this.durationMs = 0,
    this.fps = 30.0,
    this.viewsCount = 0,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.sharesCount = 0,
    this.savesCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.motionStatus = 'EXTRACTED',
    this.trajectoryUrl,
    this.motionFramesCount = 0,
    this.robotReadinessScore = 0.0,
    this.motionPhases = const [],
  });

  factory ReelModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['hashtags'] as List? ?? [];
    final rawPhases = json['motion_phases'] as List? ?? [];
    return ReelModel(
      id: json['id'] ?? '',
      creator: CreatorSummary.fromJson(json['creator'] ?? {}),
      caption: json['caption'] ?? '',
      hashtags: rawTags.map((e) => e.toString()).toList(),
      musicTitle: json['music_title'] ?? 'Original Sound · ROBOLENS',
      motionCategory: json['motion_category'] ?? 'human_manipulation',
      captureMotionForRobots: json['capture_motion_for_robots'] ?? true,
      videoUrl: json['video_url'] ?? '',
      thumbnailUrl: json['thumbnail_url'],
      durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
      fps: (json['fps'] as num?)?.toDouble() ?? 30.0,
      viewsCount: (json['views_count'] as num?)?.toInt() ?? 0,
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (json['comments_count'] as num?)?.toInt() ?? 0,
      sharesCount: (json['shares_count'] as num?)?.toInt() ?? 0,
      savesCount: (json['saves_count'] as num?)?.toInt() ?? 0,
      isLiked: json['is_liked'] ?? false,
      isSaved: json['is_saved'] ?? false,
      motionStatus: json['motion_status'] ?? 'PENDING',
      trajectoryUrl: json['trajectory_url'],
      motionFramesCount: (json['motion_frames_count'] as num?)?.toInt() ?? 0,
      robotReadinessScore: (json['robot_readiness_score'] as num?)?.toDouble() ?? 0.0,
      motionPhases: rawPhases
          .map((p) => MotionPhaseModel.fromJson(Map<String, dynamic>.from(p)))
          .toList(),
    );
  }
}
