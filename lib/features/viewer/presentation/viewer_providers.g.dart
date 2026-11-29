// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'viewer_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Loads and parses [source] off the main isolate. An HTML page is converted
/// into the same model as Markdown.
///
/// Auto-disposed: the parsed document is released when its viewer closes, and
/// a parse still running then is stopped.

@ProviderFor(document)
final documentProvider = DocumentFamily._();

/// Loads and parses [source] off the main isolate. An HTML page is converted
/// into the same model as Markdown.
///
/// Auto-disposed: the parsed document is released when its viewer closes, and
/// a parse still running then is stopped.

final class DocumentProvider
    extends
        $FunctionalProvider<
          AsyncValue<Result<ParsedDocument>>,
          Result<ParsedDocument>,
          FutureOr<Result<ParsedDocument>>
        >
    with
        $FutureModifier<Result<ParsedDocument>>,
        $FutureProvider<Result<ParsedDocument>> {
  /// Loads and parses [source] off the main isolate. An HTML page is converted
  /// into the same model as Markdown.
  ///
  /// Auto-disposed: the parsed document is released when its viewer closes, and
  /// a parse still running then is stopped.
  DocumentProvider._({
    required DocumentFamily super.from,
    required DocumentSource super.argument,
  }) : super(
         retry: null,
         name: r'documentProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$documentHash();

  @override
  String toString() {
    return r'documentProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Result<ParsedDocument>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Result<ParsedDocument>> create(Ref ref) {
    final argument = this.argument as DocumentSource;
    return document(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DocumentProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$documentHash() => r'b8353ec521bca0f270752a600469d86da4cf7eaa';

/// Loads and parses [source] off the main isolate. An HTML page is converted
/// into the same model as Markdown.
///
/// Auto-disposed: the parsed document is released when its viewer closes, and
/// a parse still running then is stopped.

final class DocumentFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Result<ParsedDocument>>,
          DocumentSource
        > {
  DocumentFamily._()
    : super(
        retry: null,
        name: r'documentProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Loads and parses [source] off the main isolate. An HTML page is converted
  /// into the same model as Markdown.
  ///
  /// Auto-disposed: the parsed document is released when its viewer closes, and
  /// a parse still running then is stopped.

  DocumentProvider call(DocumentSource source) =>
      DocumentProvider._(argument: source, from: this);

  @override
  String toString() => r'documentProvider';
}

/// Opens an already validated link outside the app.

@ProviderFor(linkOpener)
final linkOpenerProvider = LinkOpenerProvider._();

/// Opens an already validated link outside the app.

final class LinkOpenerProvider
    extends $FunctionalProvider<LinkOpener, LinkOpener, LinkOpener>
    with $Provider<LinkOpener> {
  /// Opens an already validated link outside the app.
  LinkOpenerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'linkOpenerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$linkOpenerHash();

  @$internal
  @override
  $ProviderElement<LinkOpener> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LinkOpener create(Ref ref) {
    return linkOpener(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LinkOpener value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LinkOpener>(value),
    );
  }
}

String _$linkOpenerHash() => r'4e4ec038061cbf0a1ef6f2b02d9b7ea2f266a4f2';

/// In-document search for one open document.

@ProviderFor(DocumentSearch)
final documentSearchProvider = DocumentSearchFamily._();

/// In-document search for one open document.
final class DocumentSearchProvider
    extends $NotifierProvider<DocumentSearch, SearchState> {
  /// In-document search for one open document.
  DocumentSearchProvider._({
    required DocumentSearchFamily super.from,
    required DocumentSource super.argument,
  }) : super(
         retry: null,
         name: r'documentSearchProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$documentSearchHash();

  @override
  String toString() {
    return r'documentSearchProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  DocumentSearch create() => DocumentSearch();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DocumentSearchProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$documentSearchHash() => r'1f31eda577e5988ccac75e9a6e4df6193dc0385d';

/// In-document search for one open document.

final class DocumentSearchFamily extends $Family
    with
        $ClassFamilyOverride<
          DocumentSearch,
          SearchState,
          SearchState,
          SearchState,
          DocumentSource
        > {
  DocumentSearchFamily._()
    : super(
        retry: null,
        name: r'documentSearchProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// In-document search for one open document.

  DocumentSearchProvider call(DocumentSource source) =>
      DocumentSearchProvider._(argument: source, from: this);

  @override
  String toString() => r'documentSearchProvider';
}

/// In-document search for one open document.

abstract class _$DocumentSearch extends $Notifier<SearchState> {
  late final _$args = ref.$arg as DocumentSource;
  DocumentSource get source => _$args;

  SearchState build(DocumentSource source);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SearchState, SearchState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SearchState, SearchState>,
              SearchState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
