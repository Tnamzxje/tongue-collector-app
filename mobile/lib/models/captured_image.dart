import 'image_quality_result.dart';

class CapturedImage {
  const CapturedImage({
    required this.path,
    required this.imageRole,
    required this.createdAtMillis,
    this.clientUploadId,
    this.rawImagePath,
    this.qualityResult,
  });

  final String path;
  final String imageRole;
  final int createdAtMillis;
  final String? clientUploadId;
  final String? rawImagePath;
  final ImageQualityResult? qualityResult;

  bool get qualityPassed => qualityResult?.passed ?? true;

  factory CapturedImage.fromJson(Map<String, dynamic> json) {
    final qualityJson = json['quality_result'];
    return CapturedImage(
      path: json['path'] as String,
      imageRole: json['image_role'] as String,
      createdAtMillis: json['created_at_millis'] as int? ?? 0,
      clientUploadId: json['client_upload_id'] as String?,
      rawImagePath: json['raw_image_path'] as String?,
      qualityResult: qualityJson is Map<String, dynamic>
          ? ImageQualityResult.fromJson(qualityJson)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'path': path,
      'image_role': imageRole,
      'created_at_millis': createdAtMillis,
      'client_upload_id': clientUploadId,
      'raw_image_path': rawImagePath,
      'quality_result': qualityResult?.toJson(),
    };
  }
}
