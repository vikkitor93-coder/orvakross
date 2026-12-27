import 'package:flutter/foundation.dart';

class ErrorEntry {
  ErrorEntry(this.time, this.message, this.stack);

  final DateTime time;
  final String message;
  final String? stack;

  Map<String, Object?> toJson() => {
        'time': time.toIso8601String(),
        'message': message,
        'stack': stack,
      };

  static ErrorEntry fromJson(Map<String, Object?> json) => ErrorEntry(
        DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
        json['message'] as String? ?? '',
        json['stack'] as String?,
      );
}

/// In-memory error log. Nothing is sent off the device.
class ErrorLog extends ChangeNotifier {
  final List<ErrorEntry> entries = [];

  void add(Object error, [StackTrace? stack]) {
    entries.add(ErrorEntry(DateTime.now(), error.toString(), stack?.toString()));
    if (entries.length > 200) {
      entries.removeRange(0, entries.length - 200);
    }
    notifyListeners();
  }

  void clear() {
    entries.clear();
    notifyListeners();
  }

  List<Map<String, Object?>> toJson() =>
      entries.map((e) => e.toJson()).toList();

  void loadJson(List<dynamic>? raw) {
    entries
      ..clear()
      ..addAll(
        (raw ?? const []).whereType<Map>().map(
              (e) => ErrorEntry.fromJson(Map<String, Object?>.from(e)),
            ),
      );
    notifyListeners();
  }
}

final ErrorLog appErrorLog = ErrorLog();
