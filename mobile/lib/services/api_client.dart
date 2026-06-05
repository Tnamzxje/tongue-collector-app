import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;

import '../config/app_config.dart';
import '../models/capture_session.dart';
import '../models/image_upload_result.dart';
import '../models/login_result.dart';

class ApiClient {
  const ApiClient();

  static const apiTimeout = Duration(seconds: 20);

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final response = await _withApiTimeout(
      http.post(
        _uri('/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      ),
    );
    _throwIfFailed(response);
    return LoginResult.fromJson(_jsonObject(response.body));
  }

  Future<CaptureSession> createSession({
    required String token,
    required SessionDraft draft,
    required bool consentStatus,
    String? sessionId,
    DateTime? captureTime,
  }) async {
    final response = await _withApiTimeout(
      http.post(
        _uri('/sessions'),
        headers: _jsonAuthHeaders(token),
        body: jsonEncode(
          draft.toCreateJson(
            consentStatus: consentStatus,
            sessionId: sessionId,
            captureTime: captureTime,
          ),
        ),
      ),
    );
    _throwIfFailed(response);
    return CaptureSession.fromJson(_jsonObject(response.body));
  }

  Future<CaptureSession> ensureSession({
    required String token,
    required String sessionId,
    required SessionDraft draft,
    required bool consentStatus,
    required DateTime captureTime,
  }) async {
    final response = await _withApiTimeout(
      http.post(
        _uri('/sessions'),
        headers: _jsonAuthHeaders(token),
        body: jsonEncode(
          draft.toCreateJson(
            consentStatus: consentStatus,
            sessionId: sessionId,
            captureTime: captureTime,
          ),
        ),
      ),
    );
    if (response.statusCode == 409) {
      return getSession(token: token, sessionId: sessionId);
    }
    _throwIfFailed(response);
    return CaptureSession.fromJson(_jsonObject(response.body));
  }

  Future<CaptureSession> getSession({
    required String token,
    required String sessionId,
  }) async {
    final response = await _withApiTimeout(
      http.get(
        _uri('/sessions/${Uri.encodeComponent(sessionId)}'),
        headers: _authHeaders(token),
      ),
    );
    _throwIfFailed(response);
    return CaptureSession.fromJson(_jsonObject(response.body));
  }

  Future<ImageUploadResult> uploadImage({
    required String token,
    required String sessionId,
    required String imageRole,
    required String filePath,
    required String clientUploadId,
  }) async {
    final request = http.MultipartRequest('POST', _uri('/images/upload'));
    request.headers.addAll(_authHeaders(token));
    request.fields['session_id'] = sessionId;
    request.fields['image_role'] = imageRole;
    request.fields['client_upload_id'] = clientUploadId;
    request.files.add(
      await _withApiTimeout(
        http.MultipartFile.fromPath(
          'file',
          filePath,
          contentType: _contentTypeForPath(filePath),
        ),
      ),
    );

    final streamedResponse = await _withApiTimeout(request.send());
    final response =
        await _withApiTimeout(http.Response.fromStream(streamedResponse));
    _throwIfFailed(response);
    return ImageUploadResult.fromJson(_jsonObject(response.body));
  }

  Uri _uri(String path) {
    final baseUrl = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    return Uri.parse('$baseUrl$path');
  }

  Map<String, String> _authHeaders(String token) {
    return {'Authorization': 'Bearer $token'};
  }

  Map<String, String> _jsonAuthHeaders(String token) {
    return {
      ..._authHeaders(token),
      'Content-Type': 'application/json',
    };
  }

  MediaType _contentTypeForPath(String filePath) {
    final extension = p.extension(filePath).toLowerCase();
    if (extension == '.png') {
      return MediaType('image', 'png');
    }
    return MediaType('image', 'jpeg');
  }

  Future<T> _withApiTimeout<T>(Future<T> future) {
    return future.timeout(
      apiTimeout,
      onTimeout: () => throw const ApiException(
        'Không thể kết nối máy chủ. Vui lòng kiểm tra Wi-Fi hoặc địa chỉ backend.',
      ),
    );
  }

  Map<String, dynamic> _jsonObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const ApiException('Phản hồi máy chủ không hợp lệ.');
  }

  void _throwIfFailed(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    var message = 'Yêu cầu thất bại. Vui lòng thử lại.';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } on FormatException {
      if (response.body.isNotEmpty) {
        message = response.body;
      }
    }
    throw ApiException(message);
  }
}

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
