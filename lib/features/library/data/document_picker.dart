import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';

/// Lets the user pick one document with the system file picker.
///
/// Returns null when the user cancels. Needs no storage permission: the
/// system picker hands over a private copy of the chosen file.
Future<DocumentSource?> pickDocument() async {
  // Android has no stable MIME type for ".md", so an extension filter greys
  // out valid files there. Offer everything and let the viewer check the name.
  final filter = Platform.isIOS;
  final file = await FilePicker.pickFile(
    type: filter ? FileType.custom : FileType.any,
    allowedExtensions: filter ? supportedDocumentExtensions : null,
  );
  final path = file?.path;
  if (file == null || path == null) return null;
  return (path: path, name: file.name);
}
