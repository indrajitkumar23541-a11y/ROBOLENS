class MediaAssetModel {
  final String id;
  final String assetType;
  final int fileSizeBytes;
  final String mimeType;
  final double? durationSeconds;
  final String status;

  MediaAssetModel({
    required this.id,
    required this.assetType,
    required this.fileSizeBytes,
    required this.mimeType,
    this.durationSeconds,
    required this.status,
  });

  factory MediaAssetModel.fromJson(Map<String, dynamic> json) {
    return MediaAssetModel(
      id: json['id'] ?? '',
      assetType: json['asset_type'] ?? 'RAW_VIDEO',
      fileSizeBytes: json['file_size_bytes'] ?? 0,
      mimeType: json['mime_type'] ?? 'video/mp4',
      durationSeconds: (json['duration_seconds'] as num?)?.toDouble(),
      status: json['status'] ?? 'PENDING_UPLOAD',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'asset_type': assetType,
      'file_size_bytes': fileSizeBytes,
      'mime_type': mimeType,
      'duration_seconds': durationSeconds,
      'status': status,
    };
  }
}

class SubmissionModel {
  final String id;
  final String taskId;
  final String episodeId;
  final String status;
  final int taskVersion;
  final String? rejectionReason;
  final String createdAt;
  final List<MediaAssetModel> mediaAssets;

  SubmissionModel({
    required this.id,
    required this.taskId,
    required this.episodeId,
    required this.status,
    required this.taskVersion,
    this.rejectionReason,
    required this.createdAt,
    this.mediaAssets = const [],
  });

  factory SubmissionModel.fromJson(Map<String, dynamic> json) {
    final assetsList = (json['media_assets'] as List? ?? [])
        .map((a) => MediaAssetModel.fromJson(Map<String, dynamic>.from(a)))
        .toList();

    return SubmissionModel(
      id: json['id'] ?? '',
      taskId: json['task_id'] ?? '',
      episodeId: json['episode_id'] ?? '',
      status: json['status'] ?? 'DRAFT',
      taskVersion: json['task_version'] ?? 1,
      rejectionReason: json['rejection_reason'],
      createdAt: json['created_at']?.toString() ?? '',
      mediaAssets: assetsList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'task_id': taskId,
      'episode_id': episodeId,
      'status': status,
      'task_version': taskVersion,
      'rejection_reason': rejectionReason,
      'created_at': createdAt,
      'media_assets': mediaAssets.map((a) => a.toJson()).toList(),
    };
  }
}
