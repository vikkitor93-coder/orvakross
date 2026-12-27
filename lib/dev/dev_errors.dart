import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/error_log.dart';
import 'dev_store.dart';

/// Catches Flutter and Dart errors and keeps them on the device.
class DevErrors {
  DevErrors({DevStore? store, ErrorLog? log})
      : store = store ?? DevStore.instance,
        log = log ?? appErrorLog;

  final DevStore store;
  final ErrorLog log;
  bool _listening = false;

  Future<void> install() async {
    await load();
    FlutterError.onError = (details) {
      log.add(details.exception, details.stack);
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      log.add(error, stack);
      return true;
    };
    if (!_listening) {
      log.addListener(_persistSoon);
      _listening = true;
    }
  }

  Future<void> load() async {
    final raw = await store.readJson('errors.json');
    if (raw is List) {
      log.loadJson(raw);
    }
  }

  Future<void> persist() async {
    await store.writeJson('errors.json', log.toJson());
  }

  void _persistSoon() {
    unawaited(persist());
  }

  Future<void> clear() async {
    log.clear();
    await persist();
  }

  String exportText() {
    final buf = StringBuffer();
    buf.writeln('Örvakross error log');
    buf.writeln('Entries: ${log.entries.length}');
    buf.writeln('Nothing in this file was sent anywhere.');
    buf.writeln();
    for (final entry in log.entries) {
      buf.writeln(entry.time.toIso8601String());
      buf.writeln(entry.message);
      if (entry.stack != null && entry.stack!.isNotEmpty) {
        buf.writeln(entry.stack);
      }
      buf.writeln('---');
    }
    return buf.toString();
  }

  Uint8List exportBytes() => Uint8List.fromList(utf8.encode(exportText()));
}

final DevErrors appDevErrors = DevErrors();
