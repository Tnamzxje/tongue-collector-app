import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class ImageStandardizationService {
  const ImageStandardizationService();

  static const targetAspectRatio = 3 / 4;
  static const centerCropCoverage = 0.96;
  static const maxLongSide = 1280;
  static const jpegQuality = 92;
  static const _processingTimeout = Duration(seconds: 20);

  Future<void> standardizeCapturedImage({
    required String sourcePath,
    required String targetPath,
  }) async {
    await compute(
      _standardizeImage,
      {
        'sourcePath': sourcePath,
        'targetPath': targetPath,
      },
    ).timeout(
      _processingTimeout,
      onTimeout: () => throw TimeoutException(
        'Image standardization timed out.',
        _processingTimeout,
      ),
    );
  }
}

void _standardizeImage(Map<String, String> request) {
  final sourcePath = request['sourcePath'];
  final targetPath = request['targetPath'];
  if (sourcePath == null || targetPath == null) {
    throw const FormatException('Image standardization request is invalid.');
  }

  final sourceBytes = File(sourcePath).readAsBytesSync();
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('Captured image is not readable.');
  }

  final oriented = img.bakeOrientation(decoded);
  final cropRect = _centerCropRect(
    width: oriented.width,
    height: oriented.height,
    targetAspectRatio: ImageStandardizationService.targetAspectRatio,
  );

  var standardized = img.copyCrop(
    oriented,
    x: cropRect.x,
    y: cropRect.y,
    width: cropRect.width,
    height: cropRect.height,
  );

  final longSide = standardized.width > standardized.height
      ? standardized.width
      : standardized.height;
  if (longSide > ImageStandardizationService.maxLongSide) {
    final scale = ImageStandardizationService.maxLongSide / longSide;
    standardized = img.copyResize(
      standardized,
      width: (standardized.width * scale).round(),
      height: (standardized.height * scale).round(),
      interpolation: img.Interpolation.linear,
    );
  }

  final target = File(targetPath);
  target.parent.createSync(recursive: true);
  target.writeAsBytesSync(
    img.encodeJpg(
      standardized,
      quality: ImageStandardizationService.jpegQuality,
    ),
    flush: true,
  );
}

_CropRect _centerCropRect({
  required int width,
  required int height,
  required double targetAspectRatio,
}) {
  var cropWidth = width;
  var cropHeight = (cropWidth / targetAspectRatio).round();

  if (cropHeight > height) {
    cropHeight = height;
    cropWidth = (cropHeight * targetAspectRatio).round();
  }

  cropWidth = cropWidth.clamp(1, width).toInt();
  cropHeight = cropHeight.clamp(1, height).toInt();
  cropWidth = (cropWidth * ImageStandardizationService.centerCropCoverage)
      .round()
      .clamp(1, width)
      .toInt();
  cropHeight = (cropHeight * ImageStandardizationService.centerCropCoverage)
      .round()
      .clamp(1, height)
      .toInt();

  return _CropRect(
    x: ((width - cropWidth) / 2).round(),
    y: ((height - cropHeight) / 2).round(),
    width: cropWidth,
    height: cropHeight,
  );
}

class _CropRect {
  const _CropRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final int x;
  final int y;
  final int width;
  final int height;
}
