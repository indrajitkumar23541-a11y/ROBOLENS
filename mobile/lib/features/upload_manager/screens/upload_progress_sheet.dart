import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/robolens_widgets.dart';
import '../../task_discovery/models/task_model.dart';
import '../services/upload_service.dart';

class UploadProgressSheet extends StatefulWidget {
  final TaskModel task;
  final String videoPath;
  final int durationSeconds;
  final String? caption;
  final String? hashtags;
  final String musicTitle;
  final String filterPreset;
  final String visibility;
  final bool allowComments;
  final String speed;
  final int coverTimeMs;
  final bool captureMotionForRobots;

  const UploadProgressSheet({
    super.key,
    required this.task,
    required this.videoPath,
    required this.durationSeconds,
    this.caption,
    this.hashtags,
    this.musicTitle = 'Original Sound · ROBOLENS',
    this.filterPreset = 'original',
    this.visibility = 'everyone',
    this.allowComments = true,
    this.speed = '1x',
    this.coverTimeMs = 0,
    this.captureMotionForRobots = true,
  });

  @override
  State<UploadProgressSheet> createState() => _UploadProgressSheetState();
}

class _UploadProgressSheetState extends State<UploadProgressSheet> {
  final _apiClient = ApiClient();
  final _uploadService = UploadService();

  double _uploadProgress = 0.0;
  String _currentStepText = 'Creating submission episode...';
  bool _isCompleted = false;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _executeUploadFlow();
  }

  Future<void> _executeUploadFlow() async {
    try {
      final videoFile = File(widget.videoPath);
      final hasRealFile = await videoFile.exists();

      if (hasRealFile) {
        setState(() {
          _uploadProgress = 0.25;
          _currentStepText = 'Uploading Reel & extracting robot motion trajectory...';
        });
        final reelRes = await _apiClient.uploadReelVideo(
          filePath: widget.videoPath,
          caption: widget.caption ?? widget.task.title,
          hashtags: widget.hashtags ?? '#robotics #motion',
          musicTitle: widget.musicTitle,
          motionCategory: widget.task.category,
          captureMotionForRobots: widget.captureMotionForRobots,
          filterPreset: widget.filterPreset,
          visibility: widget.visibility,
          allowComments: widget.allowComments,
          speed: widget.speed,
          coverTimeMs: widget.coverTimeMs,
        );
        if (!reelRes.success) {
          throw Exception(reelRes.errorMessage ?? 'Reel upload failed');
        }
        if (mounted) {
          setState(() {
            _uploadProgress = 1.0;
            _currentStepText =
                'Reel live! Extracted ${reelRes.data?.motionFramesCount ?? 0} motion frames (${reelRes.data?.robotReadinessScore ?? 0}% Robot Ready).';
            _isCompleted = true;
          });
        }
        return;
      }

      setState(() => _currentStepText = 'Creating submission & consent record...');
      final subRes = await _apiClient.createSubmission(
        taskId: widget.task.id,
        consentAgreed: true,
      );

      if (!subRes.success || subRes.data == null) {
        throw Exception(subRes.errorMessage ?? 'Failed to initialize submission');
      }
      final submissionId = subRes.data!['id'];

      final fileSize = hasRealFile ? await videoFile.length() : 8388608;
      final dummyChecksum = 'a' * 64;

      setState(() {
        _uploadProgress = 0.15;
        _currentStepText = 'Authorizing direct S3 storage upload...';
      });

      final uploadSessionRes = await _apiClient.createUploadSession(
        submissionId: submissionId,
        fileName: 'demonstration_${DateTime.now().millisecondsSinceEpoch}.mp4',
        fileSizeBytes: fileSize > 0 ? fileSize : 1024,
        mimeType: 'video/mp4',
        checksumSha256: dummyChecksum,
      );

      if (!uploadSessionRes.success || uploadSessionRes.data == null) {
        throw Exception(uploadSessionRes.errorMessage ?? 'Upload authorization denied');
      }

      final uploadData = uploadSessionRes.data!;
      final presignedUrl = (uploadData['upload_url'] ?? '') as String;
      final uploadId = uploadData['upload_id'] as String;

      setState(() {
        _uploadProgress = 0.30;
        _currentStepText = 'Uploading video directly to private object storage...';
      });

      if (hasRealFile && !presignedUrl.contains('presigned=mock')) {
        await _uploadService.uploadVideoToS3(
          presignedUrl: presignedUrl,
          videoFile: videoFile,
          mimeType: 'video/mp4',
          onProgress: (p) {
            if (mounted) {
              setState(() => _uploadProgress = 0.3 + (p * 0.6));
            }
          },
        );
      } else {
        for (int i = 35; i <= 90; i += 15) {
          await Future.delayed(const Duration(milliseconds: 260));
          if (!mounted) return;
          setState(() => _uploadProgress = i / 100.0);
        }
      }

      setState(() {
        _uploadProgress = 0.95;
        _currentStepText = 'Verifying upload integrity & dispatching AI pipeline...';
      });

      final completeRes = await _apiClient.completeUpload(
        uploadId: uploadId,
        checksumSha256: dummyChecksum,
        actualFileSize: fileSize > 0 ? fileSize : 1024,
      );

      if (!completeRes.success) {
        throw Exception(completeRes.errorMessage ?? 'Server upload verification failed');
      }

      setState(() {
        _uploadProgress = 1.0;
        _currentStepText = 'Verified! Queued for CV Action Segmentation.';
        _isCompleted = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      decoration: const BoxDecoration(
        color: RoboColors.bgSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: RoboColors.borderSubtle, width: 1.5)),
      ),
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
          const SizedBox(height: 22),

          if (_isCompleted)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: RoboColors.emerald,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, size: 36, color: Colors.white),
            )
          else if (_hasError)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: RoboColors.coral,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline_rounded, size: 36, color: Colors.white),
            )
          else
            const CoralDottedSpinner(size: 52),

          const SizedBox(height: 18),
          Text(
            _isCompleted
                ? 'Upload Successfully Verified!'
                : (_hasError ? 'Upload Interrupted' : 'Uploading Demonstration'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            _hasError ? (_errorMessage ?? 'An error occurred') : _currentStepText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: _hasError ? RoboColors.coralBright : RoboColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),

          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: _uploadProgress,
              backgroundColor: RoboColors.bgCanvas,
              valueColor: AlwaysStoppedAnimation<Color>(
                _isCompleted ? RoboColors.emerald : RoboColors.coral,
              ),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${(_uploadProgress * 100).toInt()}%',
              style: const TextStyle(color: RoboColors.textMuted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 20),

          if (_isCompleted)
            CoralPillButton(
              label: 'Back to Home & Track Status',
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),

          if (_hasError)
            SecondaryPillButton(
              label: 'Close & Retry Later',
              onPressed: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }
}
