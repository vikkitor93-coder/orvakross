import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../save/backup.dart';
import 'dev_capture.dart';
import 'dev_errors.dart';
import 'dev_notes.dart';
import 'dev_store.dart';

/// Extra zip files for notes, captures and the error log.
/// They stay inside the local backup. Nothing is uploaded.
class DevExport {
  DevExport({
    DevStore? store,
    DevNotes? notes,
    DevCaptures? captures,
    DevErrors? errors,
  })  : store = store ?? DevStore.instance,
        notes = notes ?? appDevNotes,
        captures = captures ?? appDevCaptures,
        errors = errors ?? appDevErrors;

  final DevStore store;
  final DevNotes notes;
  final DevCaptures captures;
  final DevErrors errors;

  Future<List<BackupExtra>> extras() async {
    await notes.load();
    await captures.load();
    await errors.load();
    final files = <BackupExtra>[
      BackupExtra.string(
        'dev/notes.json',
        const JsonEncoder.withIndent('  ').convert(
          notes.notes.map((n) => n.toJson()).toList(),
        ),
      ),
      BackupExtra.string(
        'dev/captures.json',
        const JsonEncoder.withIndent('  ').convert(
          captures.captures.map((c) => c.toJson()).toList(),
        ),
      ),
      BackupExtra.string(
        'dev/errors.json',
        const JsonEncoder.withIndent('  ').convert(errors.log.toJson()),
      ),
      BackupExtra.string('dev/errors.txt', errors.exportText()),
    ];
    for (final note in notes.notes) {
      final name = note.pictureFile;
      if (name == null) continue;
      final bytes = await store.readBytes(name);
      if (bytes != null) files.add(BackupExtra.bytes('dev/$name', bytes));
    }
    for (final capture in captures.captures) {
      final name = capture.pictureFile;
      if (name == null) continue;
      final bytes = await store.readBytes(name);
      if (bytes != null) files.add(BackupExtra.bytes('dev/$name', bytes));
    }
    return files;
  }

  Future<void> importFromZip(Uint8List zipBytes) async {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      return;
    }
    final notesFile = archive.findFile('dev/notes.json');
    if (notesFile != null) {
      final raw = jsonDecode(utf8.decode(notesFile.content));
      final loaded = ((raw as List?) ?? const [])
          .whereType<Map>()
          .map((e) => DevNote.fromJson(Map<String, Object?>.from(e)))
          .toList();
      for (final note in loaded) {
        final picture = note.pictureFile;
        if (picture == null) continue;
        final file = archive.findFile('dev/$picture');
        if (file != null) {
          await store.writeBytes(picture, Uint8List.fromList(file.content));
        }
      }
      await notes.replaceAll(loaded);
    }
    final capturesFile = archive.findFile('dev/captures.json');
    if (capturesFile != null) {
      final raw = jsonDecode(utf8.decode(capturesFile.content));
      final loaded = ((raw as List?) ?? const [])
          .whereType<Map>()
          .map((e) => DevCapture.fromJson(Map<String, Object?>.from(e)))
          .toList();
      for (final capture in loaded) {
        final picture = capture.pictureFile;
        if (picture == null) continue;
        final file = archive.findFile('dev/$picture');
        if (file != null) {
          await store.writeBytes(picture, Uint8List.fromList(file.content));
        }
      }
      await captures.replaceAll(loaded);
    }
    final errorsFile = archive.findFile('dev/errors.json');
    if (errorsFile != null) {
      final raw = jsonDecode(utf8.decode(errorsFile.content));
      if (raw is List) {
        errors.log.loadJson(raw);
        await errors.persist();
      }
    }
  }

  static List<String> fileNames(Uint8List zipBytes) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    return archive.files.map((f) => f.name).toList();
  }
}
