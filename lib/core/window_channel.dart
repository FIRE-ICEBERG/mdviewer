import 'package:flutter/services.dart';

/// Channel to the native window (macOS).
const String windowChannelName = 'xyz.agle.mdviewer/window';

const _channel = MethodChannel(windowChannelName);

/// Asks the native side to close the window.
///
/// A platform without the channel, or a native error, is ignored: there is
/// nothing else to do for a window that cannot be closed.
Future<void> closeWindow() async {
  try {
    await _channel.invokeMethod<void>('close');
  } on PlatformException {
    // Ignored on purpose.
  } on MissingPluginException {
    // Ignored on purpose.
  }
}
