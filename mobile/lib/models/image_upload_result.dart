class ImageUploadResult {
  const ImageUploadResult({
    required this.imageId,
    required this.sessionId,
    required this.imageRole,
    required this.imagePath,
    required this.clientUploadId,
    required this.fileName,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.qualityReport,
  });

  final String imageId;
  final String sessionId;
  final String imageRole;
  final String imagePath;
  final String? clientUploadId;
  final String fileName;
  final String mimeType;
  final int? fileSizeBytes;
  final QualityReport qualityReport;

  factory ImageUploadResult.fromJson(Map<String, dynamic> json) {
    return ImageUploadResult(
      imageId: json['image_id'] as String,
      sessionId: json['session_id'] as String,
      imageRole: json['image_role'] as String,
      imagePath: json['image_path'] as String,
      clientUploadId: json['client_upload_id'] as String?,
      fileName: json['file_name'] as String,
      mimeType: json['mime_type'] as String,
      fileSizeBytes: json['file_size_bytes'] as int?,
      qualityReport: QualityReport.fromJson(
        json['quality_report'] as Map<String, dynamic>,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'image_id': imageId,
      'session_id': sessionId,
      'image_role': imageRole,
      'image_path': imagePath,
      'client_upload_id': clientUploadId,
      'file_name': fileName,
      'mime_type': mimeType,
      'file_size_bytes': fileSizeBytes,
      'quality_report': qualityReport.toJson(),
    };
  }
}

class QualityReport {
  const QualityReport({
    required this.blurScore,
    required this.brightnessScore,
    required this.width,
    required this.height,
    required this.resolutionPassed,
    required this.qualityStatus,
    required this.messages,
  });

  final double blurScore;
  final double brightnessScore;
  final int width;
  final int height;
  final bool resolutionPassed;
  final String qualityStatus;
  final List<String> messages;

  factory QualityReport.fromJson(Map<String, dynamic> json) {
    return QualityReport(
      blurScore: (json['blur_score'] as num).toDouble(),
      brightnessScore: (json['brightness_score'] as num).toDouble(),
      width: json['width'] as int,
      height: json['height'] as int,
      resolutionPassed: json['resolution_passed'] as bool,
      qualityStatus: json['quality_status'] as String,
      messages: (json['messages'] as List<dynamic>)
          .map((item) => item.toString())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'blur_score': blurScore,
      'brightness_score': brightnessScore,
      'width': width,
      'height': height,
      'resolution_passed': resolutionPassed,
      'quality_status': qualityStatus,
      'messages': messages,
    };
  }
}
