import 'dart:async';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'viewer_providers.g.dart';

/// Loads and parses [source] off the main isolate. An HTML page is converted
/// into the same model as Markdown.
///
/// Auto-disposed: the parsed document is released when its viewer closes, and
/// a parse still running then is stopped.
@riverpod
Future<Result<ParsedDocument>> document(Ref ref, DocumentSource source) {
  if (!isSupportedDocumentName(source.name)) {
    return Future.value(const Err(UnsupportedFileType()));
  }
  final cancel = Completer<void>();
  ref.onDispose(cancel.complete);
  return loadDocument(
    source.path,
    html: isHtmlDocumentName(source.name),
    cancel: cancel.future,
  );
}

typedef LinkOpener = Future<bool> Function(Uri uri);

/// Opens an already validated link outside the app.
@riverpod
LinkOpener linkOpener(Ref ref) =>
    (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// In-document search for one open document.
@riverpod
class DocumentSearch extends _$DocumentSearch {
  /// How long typing must pause before a search runs.
  static const Duration debounce = Duration(milliseconds: 250);

  Timer? _pending;

  @override
  SearchState build(DocumentSource source) {
    ref.onDispose(() => _pending?.cancel());
    return SearchState.empty;
  }

  /// Searches for [query] once typing pauses. Calls made in quick succession
  /// collapse into the last one.
  void setQuery(String query) {
    _pending?.cancel();
    _pending = Timer(debounce, () => _search(query));
  }

  void _search(String query) {
    final loaded = ref.read(documentProvider(source)).value;
    final blocks = loaded is Ok<ParsedDocument>
        ? loaded.value.blocks
        : const <DocBlock>[];
    // ponytail: synchronous scan of pre-folded strings on the UI isolate.
    // Fine for the 10 MB cap; move to an isolate if profiling says otherwise.
    final matches = findMatches(blocks, query);
    state = SearchState(
      query: query,
      matches: matches,
      currentIndex: matches.isEmpty ? -1 : 0,
    );
  }

  void next() => _step(1);

  void previous() => _step(-1);

  void _step(int delta) {
    final count = state.matches.length;
    if (count == 0) return;
    state = state.withCurrent((state.currentIndex + delta) % count);
  }

  /// Drops the results and any search still waiting to run.
  void clear() {
    _pending?.cancel();
    state = SearchState.empty;
  }
}
