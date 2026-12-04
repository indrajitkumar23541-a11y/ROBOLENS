import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../storage/token_storage.dart';
import '../../features/task_discovery/models/task_model.dart';
import '../../features/submissions/models/submission_model.dart';
import '../../features/feed/models/reel_model.dart';

class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? errorMessage;

  ApiResponse({required this.success, this.data, this.errorMessage});
}

class ApiClient {
  final String baseUrl;

  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? ApiConstants.baseUrl;

  Future<Map<String, String>> _getHeaders({bool requireAuth = true}) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (requireAuth) {
      final token = await TokenStorage.getAccessToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<bool> _tryRefresh() async {
    final rt = await TokenStorage.getRefreshToken();
    if (rt == null || rt.isEmpty) return false;
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.refresh}');
      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': rt}),
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['success'] == true) {
        final data = body['data'];
        await TokenStorage.saveTokens(
          accessToken: data['access_token'],
          refreshToken: data['refresh_token'],
        );
        return true;
      }
      await TokenStorage.clearTokens();
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<http.Response> _authorizedGet(String path) async {
    final url = Uri.parse('$baseUrl$path');
    var res = await http.get(url, headers: await _getHeaders());
    if (res.statusCode == 401 && await _tryRefresh()) {
      res = await http.get(url, headers: await _getHeaders());
    }
    return res;
  }

  Future<http.Response> _authorizedPost(String path, Map<String, dynamic> payload) async {
    final url = Uri.parse('$baseUrl$path');
    var res = await http.post(url, headers: await _getHeaders(), body: jsonEncode(payload));
    if (res.statusCode == 401 && await _tryRefresh()) {
      res = await http.post(url, headers: await _getHeaders(), body: jsonEncode(payload));
    }
    return res;
  }

  Future<http.Response> _authorizedPatch(String path, Map<String, dynamic> payload) async {
    final url = Uri.parse('$baseUrl$path');
    var res = await http.patch(url, headers: await _getHeaders(), body: jsonEncode(payload));
    if (res.statusCode == 401 && await _tryRefresh()) {
      res = await http.patch(url, headers: await _getHeaders(), body: jsonEncode(payload));
    }
    return res;
  }

  // ---------------------------------------------------------------------------
  // Authentication & Recovery
  // ---------------------------------------------------------------------------
  Future<ApiResponse<Map<String, dynamic>>> login({
    required String email,
    required String password,
  }) async {
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.login}');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'username': email, 'password': password},
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final data = body['data'];
        await TokenStorage.saveTokens(
          accessToken: data['access_token'],
          refreshToken: data['refresh_token'],
        );
        return ApiResponse(success: true, data: data);
      }
      return ApiResponse(
        success: false,
        errorMessage: body['error']?['message'] ?? 'Authentication failed',
      );
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.register}');
      final response = await http.post(
        url,
        headers: await _getHeaders(requireAuth: false),
        body: jsonEncode({
          'email': email,
          'password': password,
          'full_name': fullName,
        }),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 201 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(
        success: false,
        errorMessage: body['error']?['message'] ?? 'Registration failed',
      );
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  Future<void> logout() async {
    try {
      final rt = await TokenStorage.getRefreshToken();
      await _authorizedPost(ApiConstants.logout, {'refresh_token': rt});
    } catch (_) {
      // Ignore network failure on logout; clear local tokens anyway
    }
    await TokenStorage.clearTokens();
  }

  Future<ApiResponse<Map<String, dynamic>>> getProfile() async {
    try {
      final response = await _authorizedGet(ApiConstants.profile);
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Profile load failed: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> updateProfile({required String fullName}) async {
    try {
      final response = await _authorizedPatch(ApiConstants.profile, {'full_name': fullName});
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Profile update failed: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> forgotPassword({
    required String email,
    String channel = 'email',
  }) async {
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.forgotPassword}');
      final response = await http.post(
        url,
        headers: await _getHeaders(requireAuth: false),
        body: jsonEncode({'email': email, 'channel': channel}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.verifyOtp}');
      final response = await http.post(
        url,
        headers: await _getHeaders(requireAuth: false),
        body: jsonEncode({'email': email, 'otp': otp}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message'] ?? 'Invalid OTP');
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> resetPassword({
    required String email,
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      final url = Uri.parse('$baseUrl${ApiConstants.resetPassword}');
      final response = await http.post(
        url,
        headers: await _getHeaders(requireAuth: false),
        body: jsonEncode({
          'email': email,
          'reset_token': resetToken,
          'new_password': newPassword,
        }),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message'] ?? 'Reset failed');
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Task Discovery
  // ---------------------------------------------------------------------------
  Future<ApiResponse<List<TaskModel>>> getTasks() async {
    try {
      final response = await _authorizedGet(ApiConstants.tasks);
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final list = (body['data'] as List).map((item) => TaskModel.fromJson(item)).toList();
        return ApiResponse(success: true, data: list);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to fetch tasks: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> checkTaskEligibility(String taskId) async {
    try {
      final response = await _authorizedGet('${ApiConstants.tasks}/$taskId/eligibility');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Submissions, Annotations & Upload Lifecycle
  // ---------------------------------------------------------------------------
  Future<ApiResponse<Map<String, dynamic>>> createSubmission({
    required String taskId,
    bool consentAgreed = true,
  }) async {
    try {
      final response = await _authorizedPost(ApiConstants.submissions, {
        'task_id': taskId,
        'consent_agreed': consentAgreed,
        'policy_version': '1.0',
      });
      final body = jsonDecode(response.body);
      if (response.statusCode == 201 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to create submission: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> createUploadSession({
    required String submissionId,
    required String fileName,
    required int fileSizeBytes,
    String mimeType = 'video/mp4',
    String? checksumSha256,
  }) async {
    try {
      final response = await _authorizedPost('${ApiConstants.submissions}/$submissionId/uploads', {
        'file_name': fileName,
        'file_size_bytes': fileSizeBytes,
        'mime_type': mimeType,
        'checksum_sha256': checksumSha256,
      });
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to request upload session: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> completeUpload({
    required String uploadId,
    String? checksumSha256,
    int? actualFileSize,
  }) async {
    try {
      final response = await _authorizedPost('/uploads/$uploadId/complete', {
        'checksum_sha256': checksumSha256,
        'actual_file_size': actualFileSize,
      });
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to complete upload: $e');
    }
  }

  Future<ApiResponse<List<SubmissionModel>>> getMySubmissions() async {
    try {
      final response = await _authorizedGet(ApiConstants.submissions);
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final items = (body['data']?['items'] as List? ?? [])
            .map((item) => SubmissionModel.fromJson(item))
            .toList();
        return ApiResponse(success: true, data: items);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to fetch submissions: $e');
    }
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> getSubmissionAnnotations(String submissionId) async {
    try {
      final response = await _authorizedGet('${ApiConstants.submissions}/$submissionId/annotations');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final list = List<Map<String, dynamic>>.from(body['data'] ?? []);
        return ApiResponse(success: true, data: list);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to load annotations: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> getSubmissionProcessing(String submissionId) async {
    try {
      final response = await _authorizedGet('${ApiConstants.submissions}/$submissionId/processing');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to load status: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> addHumanAnnotation({
    required String submissionId,
    required String label,
    required int startTimeMs,
    required int endTimeMs,
  }) async {
    try {
      final response = await _authorizedPost(
        '${ApiConstants.reviews}/submissions/$submissionId/annotations',
        {
          'label': label,
          'start_time_ms': startTimeMs,
          'end_time_ms': endTimeMs,
        },
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 201 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to add annotation: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // TikTok Reels & Free Robot Motion Capture APIs
  // ---------------------------------------------------------------------------
  Future<ApiResponse<List<ReelModel>>> getReelsFeed({String tab = 'for_you'}) async {
    try {
      final response = await _authorizedGet('${ApiConstants.reels}/feed?tab=$tab&limit=30');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final items = (body['data'] as List).map((e) => ReelModel.fromJson(e)).toList();
        return ApiResponse(success: true, data: items);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message'] ?? 'Failed to fetch reels');
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> toggleReelLike(String reelId) async {
    try {
      final response = await _authorizedPost('${ApiConstants.reels}/$reelId/like', {});
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Like failed: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> toggleReelSave(String reelId) async {
    try {
      final response = await _authorizedPost('${ApiConstants.reels}/$reelId/save', {});
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Save failed: $e');
    }
  }

  Future<ApiResponse<List<Map<String, dynamic>>>> getReelComments(String reelId) async {
    try {
      final response = await _authorizedGet('${ApiConstants.reels}/$reelId/comments');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final list = List<Map<String, dynamic>>.from(body['data'] as List);
        return ApiResponse(success: true, data: list);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Failed to load comments: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> postReelComment(String reelId, String text) async {
    try {
      final response = await _authorizedPost('${ApiConstants.reels}/$reelId/comments', {'body': text});
      final body = jsonDecode(response.body);
      if (response.statusCode == 201 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Comment failed: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> getReelMotion(String reelId) async {
    try {
      final response = await _authorizedGet('${ApiConstants.reels}/$reelId/motion');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Motion load failed: $e');
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> toggleFollowCreator(String userId) async {
    try {
      final response = await _authorizedPost('${ApiConstants.reels}/users/$userId/follow', {});
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return ApiResponse(success: true, data: body['data']);
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message']);
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Follow failed: $e');
    }
  }

  Future<ApiResponse<ReelModel>> uploadReelVideo({
    required String filePath,
    required String caption,
    String hashtags = '#robotics #motion',
    String musicTitle = 'Original Sound · ROBOLENS',
    String motionCategory = 'tabletop_manipulation',
    bool captureMotionForRobots = true,
    String filterPreset = 'original',
    String visibility = 'everyone',
    bool allowComments = true,
    String speed = '1x',
    int coverTimeMs = 0,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl${ApiConstants.reels}/upload');
      final req = http.MultipartRequest('POST', uri);
      final token = await TokenStorage.getAccessToken();
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      req.fields['caption'] = caption;
      req.fields['hashtags'] = hashtags;
      req.fields['music_title'] = musicTitle;
      req.fields['motion_category'] = motionCategory;
      req.fields['capture_motion_for_robots'] = captureMotionForRobots.toString();
      req.fields['filter_preset'] = filterPreset;
      req.fields['visibility'] = visibility;
      req.fields['allow_comments'] = allowComments.toString();
      req.fields['speed'] = speed;
      req.fields['cover_time_ms'] = coverTimeMs.toString();
      req.files.add(await http.MultipartFile.fromPath('file', filePath));

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final body = jsonDecode(res.body);
      if (res.statusCode == 201 && body['success'] == true) {
        return ApiResponse(success: true, data: ReelModel.fromJson(body['data']));
      }
      return ApiResponse(success: false, errorMessage: body['error']?['message'] ?? 'Reel upload failed');
    } catch (e) {
      return ApiResponse(success: false, errorMessage: 'Upload error: $e');
    }
  }
}
