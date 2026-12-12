import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';

/// Whether the system picker on [platform] filters by extension.
///
/// iOS and macOS filter fine. Android has no stable MIME type for ".md", so
/// a filter there greys out valid files.
bool pickerFiltersByExtension(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

/// The system file picker.
///
/// Needs no storage permission: the system hands over a private temporary
/// copy of the file the user chose.
class DocumentPicker {
  const new();

  /// Lets the user pick one document. Null when they cancel.
  Future<DocumentSource?> pick() async {
    // Android has no stable MIME type for ".md", so an extension filter greys
    // out valid files there. Offer everything; the name is checked on import.
    final filter = pickerFiltersByExtension(defaultTargetPlatform);
    final file = await FilePicker.pickFile(
      type: filter ? FileType.custom : FileType.any,
      allowedExtensions: filter ? openableDocumentExtensions : null,
    );
    final path = file?.path;
    if (file == null || path == null) return null;
    return (path: path, name: file.name);
  }

  /// Deletes the temporary copies made by [pick]. Call once the picked file
  /// has been imported.
  Future<void> clearTemporaryFiles() async {
    try {
      await FilePicker.clearTemporaryFiles();
    } on PlatformException {
      // Nothing to clean up, or the platform keeps no temporary copies.
    }
  }
}
