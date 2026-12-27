import 'dart:typed_data';

import 'dev_session.dart';
import 'dev_store.dart';

class DevNote {
  DevNote({
    required this.id,
    required this.time,
    required this.text,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.screen,
    required this.seed,
    required this.matchId,
    required this.data,
    required this.pictureFile,
  });

  final String id;
  final DateTime time;
  final String text;
  final double x;
  final double y;
  final double width;
  final double height;
  final String screen;
  final int? seed;
  final String? matchId;
  final Map<String, Object?> data;
  final String? pictureFile;

  Map<String, Object?> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'text': text,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'screen': screen,
        'seed': seed,
        'matchId': matchId,
        'data': data,
        'pictureFile': pictureFile,
      };

  static DevNote fromJson(Map<String, Object?> json) => DevNote(
        id: json['id'] as String? ?? '',
        time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
        text: json['text'] as String? ?? '',
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        width: (json['width'] as num?)?.toDouble() ?? 0,
        height: (json['height'] as num?)?.toDouble() ?? 0,
        screen: json['screen'] as String? ?? 'app',
        seed: json['seed'] as int?,
        matchId: json['matchId'] as String?,
        data: Map<String, Object?>.from(json['data'] as Map? ?? {}),
        pictureFile: json['pictureFile'] as String?,
      );
}

/// Mark-and-note records. Saved on the device only.
class DevNotes {
  DevNotes({DevStore? store}) : store = store ?? DevStore.instance;

  final DevStore store;
  final List<DevNote> notes = [];

  Future<void> load() async {
    final raw = await store.readJson('notes.json');
    notes
      ..clear()
      ..addAll(
        ((raw as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DevNote.fromJson(Map<String, Object?>.from(e))),
      );
  }

  Future<void> save() async {
    await store.writeJson('notes.json', notes.map((n) => n.toJson()).toList());
  }

  Future<DevNote> add({
    required String text,
    required double x,
    required double y,
    required double width,
    required double height,
    Uint8List? picture,
    Map<String, Object?>? extra,
  }) async {
    final id = 'note-${DateTime.now().millisecondsSinceEpoch}';
    String? pictureFile;
    if (picture != null && picture.isNotEmpty) {
      pictureFile = '$id.png';
      await store.writeBytes(pictureFile, picture);
    }
    final note = DevNote(
      id: id,
      time: DateTime.now(),
      text: text,
      x: x,
      y: y,
      width: width,
      height: height,
      screen: DevSession.screen,
      seed: DevSession.seed,
      matchId: DevSession.matchId,
      data: {
        ...DevSession.snapshot(),
        ...?extra,
      },
      pictureFile: pictureFile,
    );
    notes.add(note);
    await save();
    return note;
  }

  Future<void> clear() async {
    notes.clear();
    await save();
  }

  Future<void> replaceAll(List<DevNote> next) async {
    notes
      ..clear()
      ..addAll(next);
    await save();
  }
}

final DevNotes appDevNotes = DevNotes();
