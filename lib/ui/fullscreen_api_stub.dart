/// Non-web platforms have no browser Fullscreen API.
bool get fullscreenSupported => false;

bool get fullscreenActive => false;

Future<void> toggleFullscreen() async {}

void listenFullscreen(void Function() onChange) {}

void stopListeningFullscreen(void Function() onChange) {}
