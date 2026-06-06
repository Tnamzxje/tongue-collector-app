import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'image_standardization_service.dart';

class StoredCapturedImage {
  const StoredCapturedImage({
    required this.standardizedPath,
    required this.rawPath,
  });

  final String standardizedPath;
  final String rawPath;
}

class ImageFileStore {
  const ImageFileStore({
    ImageStandardizationService standardizationService =
        const ImageStandardizationService(),
  }) : _standardizationService = standardizationService;

  static const _fileTimeout = Duration(seconds: 15);
  final ImageStandardizationService _standardizationService;

  Future<StoredCapturedImage> copyCapturedImage({
    required String sourcePath,
    required String sessionId,
    required String clientUploadId,
  }) async {
    final source = File(sourcePath);
    final directory =
        await _withFileTimeout(getApplicationDocumentsDirectory());
    final targetDirectory = Directory(
      p.join(directory.path, 'tongue_collect_images', sessionId),
    );
    final rawDirectory = Directory(p.join(targetDirectory.path, 'raw'));
    await _withFileTimeout(targetDirectory.create(recursive: true));
    await _withFileTimeout(rawDirectory.create(recursive: true));

    final extension = _safeExtension(sourcePath);
    final rawPath = p.join(rawDirectory.path, '$clientUploadId$extension');
    final targetPath =
        p.join(targetDirectory.path, '${clientUploadId}_standardized.jpg');
    final rawTarget = File(rawPath);
    final target = File(targetPath);
    if (await _withFileTimeout(rawTarget.exists())) {
      await evictImageCache(rawPath);
      await _withFileTimeout(rawTarget.delete());
    }
    if (await _withFileTimeout(target.exists())) {
      await evictImageCache(targetPath);
      await _withFileTimeout(target.delete());
    }
    debugPrint('Copying raw captured image to app storage.');
    final copiedRawFile = await _withFileTimeout(source.copy(rawPath));
    debugPrint('Standardizing captured image.');
    await _standardizationService.standardizeCapturedImage(
      sourcePath: copiedRawFile.path,
      targetPath: targetPath,
    );
    await evictImageCache(targetPath);
    debugPrint('Captured image standardized.');
    return StoredCapturedImage(
      standardizedPath: targetPath,
      rawPath: copiedRawFile.path,
    );
  }

  Future<void> deleteImage(String path) async {
    try {
      final file = File(path);
      await evictImageCache(path);
      if (await _withFileTimeout(file.exists())) {
        await _withFileTimeout(file.delete());
      }
    } on Object catch (error) {
      debugPrint('Image delete skipped: $error');
      return;
    }
  }

  Future<void> evictImageCache(String path) async {
    try {
      await FileImage(File(path)).evict();
    } on Object catch (error) {
      debugPrint('Image cache eviction skipped: $error');
    }
  }

  String _safeExtension(String sourcePath) {
    final extension = p.extension(sourcePath).toLowerCase();
    if (extension == '.png' || extension == '.jpg' || extension == '.jpeg') {
      return extension;
    }
    return '.jpg';
  }

  Future<T> _withFileTimeout<T>(Future<T> future) {
    return future.timeout(
      _fileTimeout,
      onTimeout: () => throw TimeoutException(
          'Local image file operation timed out.', _fileTimeout),
    );
  }
}
