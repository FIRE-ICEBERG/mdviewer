// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'viewer_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Loads and parses [source] off the main isolate.
///
/// Auto-disposed: the parsed document is released when its viewer closes.

@ProviderFor(document)
final documentProvider = DocumentFamily._();

/// Loads and parses [source] off the main isolate.
///
/// Auto-disposed: the parsed document is released when its viewer closes.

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
  /// Loads and parses [source] off the main isolate.
  ///
  /// Auto-disposed: the parsed document is released when its viewer closes.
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

String _$documentHash() => r'95c23fb2820716f877520462e4a8b191aa5be2a9';

/// Loads and parses [source] off the main isolate.
///
/// Auto-disposed: the parsed document is released when its viewer closes.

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

  /// Loads and parses [source] off the main isolate.
  ///
  /// Auto-disposed: the parsed document is released when its viewer closes.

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
