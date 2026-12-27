import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Browser Fullscreen API. Calls must come from a user gesture to enter.
bool get fullscreenSupported => web.document.fullscreenEnabled;

bool get fullscreenActive => web.document.fullscreenElement != null;

final List<void Function()> _listeners = [];
JSFunction? _handler;

Future<void> toggleFullscreen() async {
  if (!fullscreenSupported) return;
  if (fullscreenActive) {
    await web.document.exitFullscreen().toDart;
    return;
  }
  final root = web.document.documentElement;
  if (root == null) return;
  await root.requestFullscreen().toDart;
}

void listenFullscreen(void Function() onChange) {
  _listeners.add(onChange);
  if (_handler != null) return;
  _handler = ((web.Event _) {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }).toJS;
  web.document.addEventListener('fullscreenchange', _handler);
}

void stopListeningFullscreen(void Function() onChange) {
  _listeners.remove(onChange);
  if (_listeners.isNotEmpty || _handler == null) return;
  web.document.removeEventListener('fullscreenchange', _handler);
  _handler = null;
}
