import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

class WebSafeStorage {
  final _secureStorage = const FlutterSecureStorage();

  Future<void> write({required String key, required String value}) async {
    if (kIsWeb) {
      try {
        html.window.localStorage[key] = value;
      } catch (_) {}
    }
    try {
      await _secureStorage.write(key: key, value: value);
    } catch (_) {}
  }

  Future<String?> read({required String key}) async {
    if (kIsWeb) {
      try {
        final val = html.window.localStorage[key];
        if (val != null && val.isNotEmpty) return val;
      } catch (_) {}
    }
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null) {
        if (kIsWeb) html.window.localStorage[key] = val;
        return val;
      }
    } catch (_) {}
    return null;
  }

  Future<void> delete({required String key}) async {
    if (kIsWeb) {
      try {
        html.window.localStorage.remove(key);
      } catch (_) {}
    }
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {}
  }

  Future<void> deleteAll() async {
    if (kIsWeb) {
      try {
        html.window.localStorage.clear();
      } catch (_) {}
    }
    try {
      await _secureStorage.deleteAll();
    } catch (_) {}
  }
}
