import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/auth_session.dart';

class AuthSessionStore {
  const AuthSessionStore();

  static const _fileName = 'auth_session.json';
  static const _storageTimeout = Duration(seconds: 5);
  static const _maxSessionFileBytes = 64 * 1024;

  Future<AuthSession?> loadSession() async {
    try {
      debugPrint('Auth session load started.');
      final file = await _withStorageTimeout(_sessionFile());
      if (!await _withStorageTimeout(file.exists())) {
        debugPrint('Auth session file not found.');
        return null;
      }

      final length = await _withStorageTimeout(file.length());
      if (length > _maxSessionFileBytes) {
        debugPrint('Auth session file is too large; ignoring it.');
        return null;
      }

      final text = await _withStorageTimeout(file.readAsString());
      if (text.trim().isEmpty) {
        debugPrint('Auth session file is empty.');
        return null;
      }

      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        debugPrint('Auth session file has invalid JSON shape.');
        return null;
      }
      debugPrint('Auth session restored.');
      return AuthSession.fromJson(decoded);
    } on Object catch (error) {
      debugPrint('Auth session load failed: $error');
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) async {
    final file = await _withStorageTimeout(_sessionFile());
    await _withStorageTimeout(file.parent.create(recursive: true));
    await _withStorageTimeout(
        file.writeAsString(jsonEncode(session.toJson()), flush: true));
    debugPrint('Auth session saved.');
  }

  Future<void> clearSession() async {
    try {
      final file = await _withStorageTimeout(_sessionFile());
      if (await _withStorageTimeout(file.exists())) {
        await _withStorageTimeout(file.delete());
      }
      debugPrint('Auth session cleared.');
    } on Object catch (error) {
      debugPrint('Auth session clear failed: $error');
      return;
    }
  }

  Future<File> _sessionFile() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<T> _withStorageTimeout<T>(Future<T> future) {
    return future.timeout(
      _storageTimeout,
      onTimeout: () => throw TimeoutException(
          'Local auth storage timed out.', _storageTimeout),
    );
  }
}
