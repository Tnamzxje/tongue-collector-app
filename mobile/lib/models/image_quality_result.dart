class ImageQualityResult {
  const ImageQualityResult({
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

  bool get passed => qualityStatus == 'passed';

  factory ImageQualityResult.fromJson(Map<String, dynamic> json) {
    return ImageQualityResult(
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
