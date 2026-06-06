import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/image_quality_result.dart';

class MobileQualityService {
  const MobileQualityService();

  static const minHardFailShortSide = 600;
  static const minHardFailTotalPixels = 600000;
  static const blurFailThreshold = 80.0;
  static const blurWarningThreshold = 120.0;
  static const brightnessDarkFail = 45.0;
  static const brightnessDarkWarning = 70.0;
  static const brightnessBrightWarning = 200.0;
  static const brightnessBrightFail = 225.0;
  static const maxBlurSampleSize = 512;
  static const _processingTimeout = Duration(seconds: 20);

  Future<ImageQualityResult> checkImage(String imagePath) async {
    final result = await compute(_checkImageQuality, imagePath).timeout(
      _processingTimeout,
      onTimeout: () => throw TimeoutException(
        'Local image quality check timed out.',
        _processingTimeout,
      ),
    );
    return ImageQualityResult.fromJson(result);
  }
}

Map<String, dynamic> _checkImageQuality(String imagePath) {
  final sourceBytes = File(imagePath).readAsBytesSync();
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('Captured image is not readable.');
  }

  final image = img.bakeOrientation(decoded);
  final width = image.width;
  final height = image.height;
  final grayscaleValues = _grayscaleValues(image);
  final blurScore = _laplacianVariance(
    grayscaleValues,
    width,
    height,
  );
  final brightnessScore =
      grayscaleValues.reduce((left, right) => left + right) /
          grayscaleValues.length;

  final shortSide = math.min(width, height);
  final totalPixels = width * height;
  final resolutionHardFailed =
      shortSide < MobileQualityService.minHardFailShortSide ||
          totalPixels < MobileQualityService.minHardFailTotalPixels;
  final resolutionPassed = !resolutionHardFailed;

  final messages = <String>[];
  final warnings = <String>[];

  if (blurScore < MobileQualityService.blurFailThreshold) {
    messages.add(
      'Ảnh quá mờ. Vui lòng giữ điện thoại ổn định và chụp lại.',
    );
  } else if (blurScore < MobileQualityService.blurWarningThreshold) {
    warnings.add('Ảnh hơi mờ nhưng vẫn chấp nhận được.');
  }

  if (brightnessScore < MobileQualityService.brightnessDarkFail) {
    messages.add('Ảnh quá tối. Vui lòng chụp lại ở nơi đủ sáng.');
  } else if (brightnessScore < MobileQualityService.brightnessDarkWarning) {
    warnings.add('Ảnh hơi tối nhưng vẫn chấp nhận được.');
  } else if (brightnessScore > MobileQualityService.brightnessBrightFail) {
    messages.add(
      'Ảnh quá sáng. Vui lòng tránh ánh sáng chiếu trực tiếp.',
    );
  } else if (brightnessScore > MobileQualityService.brightnessBrightWarning) {
    warnings.add('Ảnh hơi sáng nhưng vẫn chấp nhận được.');
  }

  if (resolutionHardFailed) {
    messages.add('Độ phân giải ảnh quá thấp. Vui lòng chụp lại.');
  }

  if (messages.isEmpty) {
    messages.addAll(warnings.isEmpty ? ['Ảnh đạt chất lượng.'] : warnings);
  }

  return {
    'blur_score': double.parse(blurScore.toStringAsFixed(2)),
    'brightness_score': double.parse(brightnessScore.toStringAsFixed(2)),
    'width': width,
    'height': height,
    'resolution_passed': resolutionPassed,
    'quality_status': messages.any(_isHardFailureMessage) ? 'failed' : 'passed',
    'messages': messages,
  };
}

List<int> _grayscaleValues(img.Image image) {
  final values = List<int>.filled(image.width * image.height, 0);
  var index = 0;
  for (var y = 0; y < image.height; y += 1) {
    for (var x = 0; x < image.width; x += 1) {
      values[index] = image.getPixel(x, y).luminance.round();
      index += 1;
    }
  }
  return values;
}

double _laplacianVariance(
  List<int> grayscaleValues,
  int width,
  int height,
) {
  final sample = _sampleGrayscaleValues(grayscaleValues, width, height);
  final sampleWidth = sample.width;
  final sampleHeight = sample.height;
  if (sampleWidth < 3 || sampleHeight < 3) {
    return 0;
  }

  final values = <double>[];
  for (var y = 1; y < sampleHeight - 1; y += 1) {
    final rowOffset = y * sampleWidth;
    for (var x = 1; x < sampleWidth - 1; x += 1) {
      final index = rowOffset + x;
      final laplacian = -4 * sample.values[index] +
          sample.values[index - 1] +
          sample.values[index + 1] +
          sample.values[index - sampleWidth] +
          sample.values[index + sampleWidth];
      values.add(laplacian.toDouble());
    }
  }

  if (values.isEmpty) {
    return 0;
  }

  final mean = values.reduce((left, right) => left + right) / values.length;
  final variance = values
          .map((value) => math.pow(value - mean, 2).toDouble())
          .reduce((left, right) => left + right) /
      values.length;
  return variance;
}

_SampledGrayscale _sampleGrayscaleValues(
  List<int> grayscaleValues,
  int width,
  int height,
) {
  final longSide = math.max(width, height);
  if (longSide <= MobileQualityService.maxBlurSampleSize) {
    return _SampledGrayscale(
      values: grayscaleValues,
      width: width,
      height: height,
    );
  }

  final scale = MobileQualityService.maxBlurSampleSize / longSide;
  final sampleWidth = math.max(1, (width * scale).round());
  final sampleHeight = math.max(1, (height * scale).round());
  final values = List<int>.filled(sampleWidth * sampleHeight, 0);

  for (var y = 0; y < sampleHeight; y += 1) {
    final sourceY = math.min(height - 1, (y / scale).round());
    for (var x = 0; x < sampleWidth; x += 1) {
      final sourceX = math.min(width - 1, (x / scale).round());
      values[y * sampleWidth + x] = grayscaleValues[sourceY * width + sourceX];
    }
  }

  return _SampledGrayscale(
    values: values,
    width: sampleWidth,
    height: sampleHeight,
  );
}

bool _isHardFailureMessage(String message) {
  return message.startsWith('Ảnh quá mờ') ||
      message.startsWith('Ảnh quá tối') ||
      message.startsWith('Ảnh quá sáng') ||
      message.startsWith('Độ phân giải ảnh quá thấp');
}

class _SampledGrayscale {
  const _SampledGrayscale({
    required this.values,
    required this.width,
    required this.height,
  });

  final List<int> values;
  final int width;
  final int height;
}
