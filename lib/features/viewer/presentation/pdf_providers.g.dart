// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pdf_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Opens [source] on the native PDF renderer.
///
/// Auto-disposed: the native document is closed when its viewer closes.

@ProviderFor(pdfDocument)
final pdfDocumentProvider = PdfDocumentFamily._();

/// Opens [source] on the native PDF renderer.
///
/// Auto-disposed: the native document is closed when its viewer closes.

final class PdfDocumentProvider
    extends
        $FunctionalProvider<
          AsyncValue<Result<PdfDocument>>,
          Result<PdfDocument>,
          FutureOr<Result<PdfDocument>>
        >
    with
        $FutureModifier<Result<PdfDocument>>,
        $FutureProvider<Result<PdfDocument>> {
  /// Opens [source] on the native PDF renderer.
  ///
  /// Auto-disposed: the native document is closed when its viewer closes.
  PdfDocumentProvider._({
    required PdfDocumentFamily super.from,
    required DocumentSource super.argument,
  }) : super(
         retry: null,
         name: r'pdfDocumentProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$pdfDocumentHash();

  @override
  String toString() {
    return r'pdfDocumentProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Result<PdfDocument>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Result<PdfDocument>> create(Ref ref) {
    final argument = this.argument as DocumentSource;
    return pdfDocument(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PdfDocumentProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$pdfDocumentHash() => r'c0684cbf8f36fc6b2feaf2debd72b88add56a513';

/// Opens [source] on the native PDF renderer.
///
/// Auto-disposed: the native document is closed when its viewer closes.

final class PdfDocumentFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Result<PdfDocument>>,
          DocumentSource
        > {
  PdfDocumentFamily._()
    : super(
        retry: null,
        name: r'pdfDocumentProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Opens [source] on the native PDF renderer.
  ///
  /// Auto-disposed: the native document is closed when its viewer closes.

  PdfDocumentProvider call(DocumentSource source) =>
      PdfDocumentProvider._(argument: source, from: this);

  @override
  String toString() => r'pdfDocumentProvider';
}

/// PNG bytes of one rendered page.
///
/// Auto-disposed with no cache of its own: a page scrolled out of the lazy
/// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
/// frames for scroll-back.

@ProviderFor(pdfPage)
final pdfPageProvider = PdfPageFamily._();

/// PNG bytes of one rendered page.
///
/// Auto-disposed with no cache of its own: a page scrolled out of the lazy
/// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
/// frames for scroll-back.

final class PdfPageProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List>,
          Uint8List,
          FutureOr<Uint8List>
        >
    with $FutureModifier<Uint8List>, $FutureProvider<Uint8List> {
  /// PNG bytes of one rendered page.
  ///
  /// Auto-disposed with no cache of its own: a page scrolled out of the lazy
  /// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
  /// frames for scroll-back.
  PdfPageProvider._({
    required PdfPageFamily super.from,
    required PdfPageRequest super.argument,
  }) : super(
         retry: null,
         name: r'pdfPageProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$pdfPageHash();

  @override
  String toString() {
    return r'pdfPageProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List> create(Ref ref) {
    final argument = this.argument as PdfPageRequest;
    return pdfPage(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PdfPageProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$pdfPageHash() => r'0518124dbea939b57c6289d1c9360d581030e888';

/// PNG bytes of one rendered page.
///
/// Auto-disposed with no cache of its own: a page scrolled out of the lazy
/// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
/// frames for scroll-back.

final class PdfPageFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List>, PdfPageRequest> {
  PdfPageFamily._()
    : super(
        retry: null,
        name: r'pdfPageProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// PNG bytes of one rendered page.
  ///
  /// Auto-disposed with no cache of its own: a page scrolled out of the lazy
  /// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
  /// frames for scroll-back.

  PdfPageProvider call(PdfPageRequest request) =>
      PdfPageProvider._(argument: request, from: this);

  @override
  String toString() => r'pdfPageProvider';
}

/// PNG bytes of one region of a page, rendered at full resolution.
///
/// Auto-disposed like [pdfPage]: a region that is no longer on screen
/// releases its bytes. Never retried: a failed sharp layer waits for the next
/// rest instead of queueing more renders on the native side.

@ProviderFor(pdfPageDetail)
final pdfPageDetailProvider = PdfPageDetailFamily._();

/// PNG bytes of one region of a page, rendered at full resolution.
///
/// Auto-disposed like [pdfPage]: a region that is no longer on screen
/// releases its bytes. Never retried: a failed sharp layer waits for the next
/// rest instead of queueing more renders on the native side.

final class PdfPageDetailProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List>,
          Uint8List,
          FutureOr<Uint8List>
        >
    with $FutureModifier<Uint8List>, $FutureProvider<Uint8List> {
  /// PNG bytes of one region of a page, rendered at full resolution.
  ///
  /// Auto-disposed like [pdfPage]: a region that is no longer on screen
  /// releases its bytes. Never retried: a failed sharp layer waits for the next
  /// rest instead of queueing more renders on the native side.
  PdfPageDetailProvider._({
    required PdfPageDetailFamily super.from,
    required PdfDetailRequest super.argument,
  }) : super(
         retry: _noRetry,
         name: r'pdfPageDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$pdfPageDetailHash();

  @override
  String toString() {
    return r'pdfPageDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List> create(Ref ref) {
    final argument = this.argument as PdfDetailRequest;
    return pdfPageDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PdfPageDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$pdfPageDetailHash() => r'7f29681763579d9b566cd41a09be14367019cddb';

/// PNG bytes of one region of a page, rendered at full resolution.
///
/// Auto-disposed like [pdfPage]: a region that is no longer on screen
/// releases its bytes. Never retried: a failed sharp layer waits for the next
/// rest instead of queueing more renders on the native side.

final class PdfPageDetailFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List>, PdfDetailRequest> {
  PdfPageDetailFamily._()
    : super(
        retry: _noRetry,
        name: r'pdfPageDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// PNG bytes of one region of a page, rendered at full resolution.
  ///
  /// Auto-disposed like [pdfPage]: a region that is no longer on screen
  /// releases its bytes. Never retried: a failed sharp layer waits for the next
  /// rest instead of queueing more renders on the native side.

  PdfPageDetailProvider call(PdfDetailRequest request) =>
      PdfPageDetailProvider._(argument: request, from: this);

  @override
  String toString() => r'pdfPageDetailProvider';
}

/// How far the pages of one PDF are zoomed, as a multiple of fit-width.
///
/// The zoom is 1.25 to the power of a whole step count, so stepping back
/// always lands on exactly 1.0.
///
/// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.

@ProviderFor(PdfZoom)
final pdfZoomProvider = PdfZoomFamily._();

/// How far the pages of one PDF are zoomed, as a multiple of fit-width.
///
/// The zoom is 1.25 to the power of a whole step count, so stepping back
/// always lands on exactly 1.0.
///
/// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.
final class PdfZoomProvider extends $NotifierProvider<PdfZoom, double> {
  /// How far the pages of one PDF are zoomed, as a multiple of fit-width.
  ///
  /// The zoom is 1.25 to the power of a whole step count, so stepping back
  /// always lands on exactly 1.0.
  ///
  /// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.
  PdfZoomProvider._({
    required PdfZoomFamily super.from,
    required DocumentSource super.argument,
  }) : super(
         retry: null,
         name: r'pdfZoomProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$pdfZoomHash();

  @override
  String toString() {
    return r'pdfZoomProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  PdfZoom create() => PdfZoom();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(double value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<double>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PdfZoomProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$pdfZoomHash() => r'f362e5e10df2f8660aab0d7e7030671eda8f8354';

/// How far the pages of one PDF are zoomed, as a multiple of fit-width.
///
/// The zoom is 1.25 to the power of a whole step count, so stepping back
/// always lands on exactly 1.0.
///
/// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.

final class PdfZoomFamily extends $Family
    with $ClassFamilyOverride<PdfZoom, double, double, double, DocumentSource> {
  PdfZoomFamily._()
    : super(
        retry: null,
        name: r'pdfZoomProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How far the pages of one PDF are zoomed, as a multiple of fit-width.
  ///
  /// The zoom is 1.25 to the power of a whole step count, so stepping back
  /// always lands on exactly 1.0.
  ///
  /// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.

  PdfZoomProvider call(DocumentSource source) =>
      PdfZoomProvider._(argument: source, from: this);

  @override
  String toString() => r'pdfZoomProvider';
}

/// How far the pages of one PDF are zoomed, as a multiple of fit-width.
///
/// The zoom is 1.25 to the power of a whole step count, so stepping back
/// always lands on exactly 1.0.
///
/// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.

abstract class _$PdfZoom extends $Notifier<double> {
  late final _$args = ref.$arg as DocumentSource;
  DocumentSource get source => _$args;

  double build(DocumentSource source);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<double, double>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<double, double>,
              double,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
