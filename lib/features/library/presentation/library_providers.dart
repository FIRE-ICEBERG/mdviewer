import 'package:mdviewer/features/library/data/document_picker.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_providers.g.dart';

typedef DocumentPicker = Future<DocumentSource?> Function();

/// Shows the system file picker. Null result means the user cancelled.
@riverpod
DocumentPicker documentPicker(Ref ref) => pickDocument;
