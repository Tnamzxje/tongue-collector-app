import 'captured_image.dart';
import 'capture_session.dart';
import 'image_upload_result.dart';

class LocalCaptureStatus {
  static const draft = 'draft';
  static const captured = 'captured';
  static const pendingUpload = 'pending_upload';
  static const uploading = 'uploading';
  static const uploaded = 'uploaded';
  static const uploadFailed = 'upload_failed';
}

class LocalCaptureSession {
  const LocalCaptureSession({
    required this.localId,
    required this.sessionId,
    required this.draft,
    required this.consentStatus,
    required this.captureTime,
    required this.status,
    required this.images,
    required this.selectedImageIndex,
    required this.uploadResults,
    required this.createdAt,
    required this.updatedAt,
    this.lastError,
  });

  final String localId;
  final String sessionId;
  final SessionDraft draft;
  final bool consentStatus;
  final DateTime captureTime;
  final String status;
  final List<CapturedImage> images;
  final int selectedImageIndex;
  final List<ImageUploadResult> uploadResults;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? lastError;

  factory LocalCaptureSession.create({
    required SessionDraft draft,
    required bool consentStatus,
  }) {
    final now = DateTime.now();
    final idPart = now.microsecondsSinceEpoch.toString();
    return LocalCaptureSession(
      localId: 'LOCAL_$idPart',
      sessionId: 'SESSION_$idPart',
      draft: draft,
      consentStatus: consentStatus,
      captureTime: now,
      status: LocalCaptureStatus.draft,
      images: const [],
      selectedImageIndex: 0,
      uploadResults: const [],
      createdAt: now,
      updatedAt: now,
    );
  }

  factory LocalCaptureSession.fromJson(Map<String, dynamic> json) {
    return LocalCaptureSession(
      localId: json['local_id'] as String,
      sessionId: json['session_id'] as String,
      draft: SessionDraft.fromJson(json['draft'] as Map<String, dynamic>),
      consentStatus: json['consent_status'] as bool,
      captureTime: DateTime.parse(json['capture_time'] as String),
      status: json['status'] as String,
      images: (json['images'] as List<dynamic>)
          .map((item) => CapturedImage.fromJson(item as Map<String, dynamic>))
          .toList(),
      selectedImageIndex: json['selected_image_index'] as int,
      uploadResults: (json['upload_results'] as List<dynamic>)
          .map((item) =>
              ImageUploadResult.fromJson(item as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      lastError: json['last_error'] as String?,
    );
  }

  CaptureSession toCaptureSession() {
    return CaptureSession.local(
      sessionId: sessionId,
      draft: draft,
      captureTime: captureTime,
      consentStatus: consentStatus,
      uploadStatus: status,
    );
  }

  LocalCaptureSession copyWith({
    SessionDraft? draft,
    String? status,
    List<CapturedImage>? images,
    int? selectedImageIndex,
    List<ImageUploadResult>? uploadResults,
    String? lastError,
    bool clearLastError = false,
    DateTime? updatedAt,
  }) {
    return LocalCaptureSession(
      localId: localId,
      sessionId: sessionId,
      draft: draft ?? this.draft,
      consentStatus: consentStatus,
      captureTime: captureTime,
      status: status ?? this.status,
      images: images ?? this.images,
      selectedImageIndex: selectedImageIndex ?? this.selectedImageIndex,
      uploadResults: uploadResults ?? this.uploadResults,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      lastError: clearLastError ? null : lastError ?? this.lastError,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'local_id': localId,
      'session_id': sessionId,
      'draft': draft.toJson(),
      'consent_status': consentStatus,
      'capture_time': captureTime.toUtc().toIso8601String(),
      'status': status,
      'images': images.map((image) => image.toJson()).toList(),
      'selected_image_index': selectedImageIndex,
      'upload_results': uploadResults.map((result) => result.toJson()).toList(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'last_error': lastError,
    };
  }
}
