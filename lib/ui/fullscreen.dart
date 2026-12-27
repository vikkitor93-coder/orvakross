import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'fullscreen_api_stub.dart'
    if (dart.library.js_interop) 'fullscreen_api_web.dart' as api;

/// Test override. Null means use the real platform check.
@visibleForTesting
bool? debugShowFullscreenControl;

/// Shown only on web, and only when the browser exposes the Fullscreen API.
bool get showFullscreenControl {
  final override = debugShowFullscreenControl;
  if (override != null) return override;
  return kIsWeb && api.fullscreenSupported;
}

bool get fullscreenIsActive => api.fullscreenActive;

Future<void> toggleAppFullscreen() => api.toggleFullscreen();

/// Compact expand/collapse control. Hidden when [showFullscreenControl] is false.
class FullscreenButton extends StatefulWidget {
  const FullscreenButton({
    super.key,
    required this.label,
    this.color,
  });

  final String label;
  final Color? color;

  @override
  State<FullscreenButton> createState() => _FullscreenButtonState();
}

class _FullscreenButtonState extends State<FullscreenButton> {
  @override
  void initState() {
    super.initState();
    api.listenFullscreen(_onFullscreenChange);
  }

  @override
  void dispose() {
    api.stopListeningFullscreen(_onFullscreenChange);
    super.dispose();
  }

  void _onFullscreenChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!showFullscreenControl) return const SizedBox.shrink();
    final active = fullscreenIsActive;
    return IconButton(
      key: const ValueKey('fullscreen-toggle'),
      tooltip: widget.label,
      onPressed: () async {
        await toggleAppFullscreen();
        if (mounted) setState(() {});
      },
      icon: Icon(
        active ? Icons.fullscreen_exit : Icons.fullscreen,
        color: widget.color,
      ),
    );
  }
}

/// Settings row with the same visibility rule as [FullscreenButton].
class FullscreenSettingsTile extends StatefulWidget {
  const FullscreenSettingsTile({
    super.key,
    required this.label,
  });

  final String label;

  @override
  State<FullscreenSettingsTile> createState() => _FullscreenSettingsTileState();
}

class _FullscreenSettingsTileState extends State<FullscreenSettingsTile> {
  @override
  void initState() {
    super.initState();
    api.listenFullscreen(_onFullscreenChange);
  }

  @override
  void dispose() {
    api.stopListeningFullscreen(_onFullscreenChange);
    super.dispose();
  }

  void _onFullscreenChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!showFullscreenControl) return const SizedBox.shrink();
    final active = fullscreenIsActive;
    return ListTile(
      key: const ValueKey('fullscreen-settings'),
      title: Text(widget.label),
      trailing: Icon(active ? Icons.fullscreen_exit : Icons.fullscreen),
      onTap: () async {
        await toggleAppFullscreen();
        if (mounted) setState(() {});
      },
    );
  }
}
