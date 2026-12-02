import 'package:flutter_test/flutter_test.dart';
import 'package:robolens_mobile/features/feed/models/reel_model.dart';

void main() {
  test('ReelModel deserializes TikTok + Robot Motion Capture contract', () {
    final reel = ReelModel.fromJson({
      'id': 'reel_01',
      'creator': {
        'user_id': 'u_01',
        'username': 'robolens_lab',
        'full_name': 'ROBOLENS Lab',
        'is_following': true,
      },
      'caption': 'Cup pick and place arc',
      'hashtags': ['robotics', 'pickplace'],
      'motion_category': 'tabletop_manipulation',
      'capture_motion_for_robots': true,
      'video_url': '/api/v1/reels/reel_01/stream',
      'likes_count': 42,
      'comments_count': 5,
      'is_liked': true,
      'motion_status': 'EXTRACTED',
      'motion_frames_count': 96,
      'robot_readiness_score': 91.5,
      'motion_phases': [
        {
          'label': 'reach_for_object',
          'start_time_ms': 0,
          'end_time_ms': 1200,
          'confidence': 0.94,
        },
      ],
    });

    expect(reel.id, 'reel_01');
    expect(reel.creator.username, 'robolens_lab');
    expect(reel.creator.isFollowing, isTrue);
    expect(reel.isLiked, isTrue);
    expect(reel.robotReadinessScore, 91.5);
    expect(reel.motionFramesCount, 96);
    expect(reel.motionPhases.length, 1);
    expect(reel.motionPhases.first.label, 'reach_for_object');
  });
}
