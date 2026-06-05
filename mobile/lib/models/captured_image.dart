class CapturedImage {
  const CapturedImage({
    required this.path,
    required this.imageRole,
    this.clientUploadId,
    this.rawImagePath,
  });

  final String path;
  final String imageRole;
  final String? clientUploadId;
  final String? rawImagePath;

  factory CapturedImage.fromJson(Map<String, dynamic> json) {
    return CapturedImage(
      path: json['path'] as String,
      imageRole: json['image_role'] as String,
      clientUploadId: json['client_upload_id'] as String?,
      rawImagePath: json['raw_image_path'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'path': path,
      'image_role': imageRole,
      'client_upload_id': clientUploadId,
      'raw_image_path': rawImagePath,
    };
  }
}
