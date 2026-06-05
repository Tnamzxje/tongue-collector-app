import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class DeviceCaptureInfo {
  const DeviceCaptureInfo({
    required this.deviceLabel,
    required this.devicePlatform,
    required this.deviceOsVersion,
    required this.deviceSdk,
    required this.deviceAppInstallId,
  });

  final String deviceLabel;
  final String devicePlatform;
  final String deviceOsVersion;
  final String deviceSdk;
  final String deviceAppInstallId;

  String get deviceNameForBackend {
    final parts = [
      deviceLabel,
      deviceOsVersion,
      if (deviceSdk.isNotEmpty) 'SDK $deviceSdk',
      deviceAppInstallId,
    ].where((part) => part.trim().isNotEmpty).join(' / ');
    return _truncate(parts, 120);
  }
}

class DeviceInfoService {
  const DeviceInfoService();

  static const _installIdFileName = 'device_app_install_id.txt';
  static const _storageTimeout = Duration(seconds: 5);

  Future<DeviceCaptureInfo> loadDeviceInfo() async {
    final installId = await _loadOrCreateInstallId();

    try {
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        final label = _deviceLabel(
          manufacturer: androidInfo.manufacturer,
          model: androidInfo.model,
          brand: androidInfo.brand,
        );
        return DeviceCaptureInfo(
          deviceLabel: label,
          devicePlatform: 'android',
          deviceOsVersion: 'Android ${androidInfo.version.release}',
          deviceSdk: androidInfo.version.sdkInt.toString(),
          deviceAppInstallId: installId,
        );
      }
    } on Object catch (error) {
      debugPrint('Device info fallback used: $error');
    }

    return DeviceCaptureInfo(
      deviceLabel: 'Unknown Android Device',
      devicePlatform: Platform.operatingSystem,
      deviceOsVersion: Platform.operatingSystemVersion,
      deviceSdk: '',
      deviceAppInstallId: installId,
    );
  }

  Future<String> _loadOrCreateInstallId() async {
    try {
      final directory = await _withTimeout(getApplicationSupportDirectory());
      final file = File('${directory.path}/$_installIdFileName');
      if (await _withTimeout(file.exists())) {
        final existing = (await _withTimeout(file.readAsString())).trim();
        if (existing.startsWith('DEVICE_') && existing.length <= 32) {
          return existing;
        }
      }

      final installId = _generateInstallId();
      await _withTimeout(file.parent.create(recursive: true));
      await _withTimeout(file.writeAsString(installId, flush: true));
      return installId;
    } on Object catch (error) {
      debugPrint('Device install id fallback used: $error');
      return _generateInstallId();
    }
  }

  Future<T> _withTimeout<T>(Future<T> future) {
    return future.timeout(
      _storageTimeout,
      onTimeout: () => throw TimeoutException(
        'Device info storage timed out.',
        _storageTimeout,
      ),
    );
  }
}

String _deviceLabel({
  required String manufacturer,
  required String model,
  required String brand,
}) {
  final parts = <String>[];
  for (final value in [manufacturer, model, brand]) {
    final cleaned = _cleanPart(value);
    if (cleaned.isNotEmpty &&
        !parts.any((part) => part.toLowerCase() == cleaned.toLowerCase())) {
      parts.add(cleaned);
    }
  }
  if (parts.isEmpty) {
    return 'Unknown Android Device';
  }
  return _truncate(parts.join(' '), 80);
}

String _cleanPart(String value) {
  return value.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _generateInstallId() {
  final random = Random.secure();
  final bytes = List<int>.generate(4, (_) => random.nextInt(256));
  final hex =
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return 'DEVICE_${hex.toUpperCase()}';
}

String _truncate(String value, int maxLength) {
  if (value.length <= maxLength) {
    return value;
  }
  return value.substring(0, maxLength);
}
