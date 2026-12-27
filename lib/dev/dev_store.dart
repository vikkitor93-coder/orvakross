import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local files for developer notes, captures and the error log.
/// Nothing is uploaded.
class DevStore {
  DevStore({this.rootOverride});

  static DevStore instance = DevStore();

  /// Tests inject a temporary directory here.
  final Directory? rootOverride;

  static const _prefsNotes = 'orvakross.dev.notes';
  static const _prefsErrors = 'orvakross.dev.errors';
  static const _prefsCaptures = 'orvakross.dev.captures';

  Directory? _cachedRoot;

  Future<Directory?> root() async {
    if (rootOverride != null) {
      if (!rootOverride!.existsSync()) {
        rootOverride!.createSync(recursive: true);
      }
      return rootOverride;
    }
    if (_cachedRoot != null) return _cachedRoot;
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/orvakross-dev');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      _cachedRoot = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> file(String name) async {
    final dir = await root();
    if (dir == null) return null;
    return File('${dir.path}/$name');
  }

  Future<void> writeJson(String name, Object value) async {
    final encoded = const JsonEncoder.withIndent('  ').convert(value);
    final target = await file(name);
    if (target != null) {
      target.writeAsStringSync(encoded);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey(name), encoded);
  }

  Future<dynamic> readJson(String name) async {
    final target = await file(name);
    if (target != null && target.existsSync()) {
      return jsonDecode(target.readAsStringSync());
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey(name));
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw);
  }

  Future<void> writeBytes(String name, Uint8List bytes) async {
    final target = await file(name);
    if (target != null) {
      target.writeAsBytesSync(bytes, flush: true);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey(name), base64Encode(bytes));
  }

  Future<Uint8List?> readBytes(String name) async {
    final target = await file(name);
    if (target != null && target.existsSync()) {
      return target.readAsBytesSync();
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey(name));
    if (raw == null || raw.isEmpty) return null;
    return Uint8List.fromList(base64Decode(raw));
  }

  Future<List<String>> listFiles() async {
    final dir = await root();
    if (dir == null || !dir.existsSync()) return const [];
    return dir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();
  }

  String _prefsKey(String name) {
    if (name == 'notes.json') return _prefsNotes;
    if (name == 'errors.json') return _prefsErrors;
    if (name == 'captures.json') return _prefsCaptures;
    return 'orvakross.dev.$name';
  }
}
