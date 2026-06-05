import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/local_capture_session.dart';

class OfflineUploadStore {
  const OfflineUploadStore();

  static const _fileName = 'offline_upload_queue.json';
  static const _storageTimeout = Duration(seconds: 5);
  static const _maxQueueFileBytes = 2 * 1024 * 1024;

  Future<List<LocalCaptureSession>> loadSessions() async {
    try {
      debugPrint('Offline queue load started.');
      final file = await _withStorageTimeout(_queueFile());
      if (!await _withStorageTimeout(file.exists())) {
        debugPrint('Offline queue file not found.');
        return [];
      }

      final length = await _withStorageTimeout(file.length());
      if (length > _maxQueueFileBytes) {
        debugPrint('Offline queue file is too large; ignoring it.');
        return [];
      }

      final text = await _withStorageTimeout(file.readAsString());
      if (text.trim().isEmpty) {
        debugPrint('Offline queue file is empty.');
        return [];
      }

      final decoded =
          await compute(_decodeQueueJson, text).timeout(_storageTimeout);
      final sessions = decoded.map(LocalCaptureSession.fromJson).toList();
      debugPrint('Offline queue loaded: ${sessions.length} sessions.');
      return sessions;
    } on Object catch (error) {
      debugPrint('Offline queue load failed: $error');
      return [];
    }
  }

  Future<void> saveSessions(List<LocalCaptureSession> sessions) async {
    final file = await _withStorageTimeout(_queueFile());
    await _withStorageTimeout(file.parent.create(recursive: true));
    final data =
        sessions.map((session) => session.toJson()).toList(growable: false);
    final encoded =
        await compute(_encodeQueueJson, data).timeout(_storageTimeout);
    await _withStorageTimeout(file.writeAsString(encoded, flush: true));
    debugPrint('Offline queue saved: ${sessions.length} sessions.');
  }

  Future<File> _queueFile() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<T> _withStorageTimeout<T>(Future<T> future) {
    return future.timeout(
      _storageTimeout,
      onTimeout: () => throw TimeoutException(
          'Offline queue storage timed out.', _storageTimeout),
    );
  }
}

List<Map<String, dynamic>> _decodeQueueJson(String text) {
  final decoded = jsonDecode(text);
  if (decoded is! List<dynamic>) {
    return [];
  }

  final items = <Map<String, dynamic>>[];
  for (final item in decoded) {
    if (item is Map<String, dynamic>) {
      items.add(item);
    } else if (item is Map) {
      items.add(Map<String, dynamic>.from(item));
    }
  }
  return items;
}

String _encodeQueueJson(List<Map<String, dynamic>> sessions) {
  return jsonEncode(sessions);
}
