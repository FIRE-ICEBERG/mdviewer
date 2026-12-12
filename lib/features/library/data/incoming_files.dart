import 'package:flutter/services.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';

/// A file another app asked this app to open ("Open with" or the share
/// sheet). The native side is `MainActivity.kt` on Android and
/// `IncomingFilesPlugin` in `AppDelegate.swift` on iOS
/// (`ios/Runner/`) and macOS (`macos/Runner/`).
///
/// Deliberately without value equality: handing over the same file twice is
/// two separate requests.
sealed class IncomingFile {
  const new();
}

/// The platform copied the file into the app's cache; it is ready to import.
final class IncomingDocument extends IncomingFile {
  const new(this.source);

  final DocumentSource source;
}

/// The platform could not hand the file over.
final class IncomingRejected extends IncomingFile {
  const new({required this.name, required this.failure});

  final String name;
  final AppFailure failure;
}

/// Decodes what the native side sends for an incoming file.
///
/// - `{path, name}`: copied and ready.
/// - `{name, tooLargeBytes}`: over the size limit, not copied. The size is
///   null when the copy was cut off at the limit and the real size is unknown.
/// - `{name, ...}`: could not be read.
///
/// Anything else is ignored.
IncomingFile? parseIncomingFile(Object? payload) => switch (payload) {
  {'path': final String path, 'name': final String name} => IncomingDocument((
    path: path,
    name: name,
  )),
  {'name': final String name, 'tooLargeBytes': final int? size} =>
    IncomingRejected(
      name: name,
      failure: FileTooLarge(sizeBytes: size, limitBytes: maxDocumentBytes),
    ),
  {'name': final String name} => IncomingRejected(
    name: name,
    failure: const FileUnreadable(),
  ),
  _ => null,
};

/// Channel to the small native layer in `MainActivity.kt` and
/// `IncomingFilesPlugin.swift` that receives files from other apps.
///
/// The native side reads the content URI or file URL, which Dart cannot do,
/// and enforces the size limit while copying.
class IncomingFiles {
  const new();

  static const String channelName = 'xyz.agle.mdviewer/incoming_files';
  static const _methods = MethodChannel(channelName);
  static const _events = EventChannel('$channelName/events');

  /// The file the app was launched with, or null for a normal launch.
  Future<IncomingFile?> initialFile() async =>
      parseIncomingFile(await _methods.invokeMethod<Object?>('getInitialFile'));

  /// Files handed over while the app is already running.
  Stream<IncomingFile> get opened => _events
      .receiveBroadcastStream()
      .map(parseIncomingFile)
      .where((file) => file != null)
      .cast<IncomingFile>();
}
