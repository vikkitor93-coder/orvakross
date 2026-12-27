import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../save/profile.dart';
import 'dev_session.dart';
import 'dev_store.dart';

class DevCapture {
  DevCapture({
    required this.id,
    required this.time,
    required this.screen,
    required this.seed,
    required this.matchId,
    required this.state,
    required this.pictureFile,
  });

  final String id;
  final DateTime time;
  final String screen;
  final int? seed;
  final String? matchId;
  final Map<String, Object?> state;
  final String? pictureFile;

  Map<String, Object?> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'screen': screen,
        'seed': seed,
        'matchId': matchId,
        'state': state,
        'pictureFile': pictureFile,
      };

  static DevCapture fromJson(Map<String, Object?> json) => DevCapture(
        id: json['id'] as String? ?? '',
        time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
        screen: json['screen'] as String? ?? 'app',
        seed: json['seed'] as int?,
        matchId: json['matchId'] as String?,
        state: Map<String, Object?>.from(json['state'] as Map? ?? {}),
        pictureFile: json['pictureFile'] as String?,
      );
}

/// Screenshots plus the exact app state. Local only.
class DevCaptures {
  DevCaptures({DevStore? store}) : store = store ?? DevStore.instance;

  final DevStore store;
  final List<DevCapture> captures = [];

  Future<void> load() async {
    final raw = await store.readJson('captures.json');
    captures
      ..clear()
      ..addAll(
        ((raw as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DevCapture.fromJson(Map<String, Object?>.from(e))),
      );
  }

  Future<void> save() async {
    await store.writeJson(
      'captures.json',
      captures.map((c) => c.toJson()).toList(),
    );
  }

  Future<Uint8List?> grabPng({GlobalKey? key}) async {
    final target = key ?? DevSession.captureKey;
    final context = target.currentContext;
    if (context == null) return null;
    final boundary = context.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) return null;
    return bytes.buffer.asUint8List();
  }

  Future<DevCapture> captureNow({
    required Profile profile,
    Uint8List? picture,
  }) async {
    final id = 'capture-${DateTime.now().millisecondsSinceEpoch}';
    final png = picture ?? await grabPng();
    String? pictureFile;
    if (png != null && png.isNotEmpty) {
      pictureFile = '$id.png';
      await store.writeBytes(pictureFile, png);
    }
    final capture = DevCapture(
      id: id,
      time: DateTime.now(),
      screen: DevSession.screen,
      seed: DevSession.seed,
      matchId: DevSession.matchId,
      state: {
        ...DevSession.snapshot(),
        'profile': profile.toJson(),
      },
      pictureFile: pictureFile,
    );
    captures.add(capture);
    await save();
    return capture;
  }

  Future<void> clear() async {
    captures.clear();
    await save();
  }

  Future<void> replaceAll(List<DevCapture> next) async {
    captures
      ..clear()
      ..addAll(next);
    await save();
  }
}

final DevCaptures appDevCaptures = DevCaptures();
