// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(documentPicker)
final documentPickerProvider = DocumentPickerProvider._();

final class DocumentPickerProvider
    extends $FunctionalProvider<DocumentPicker, DocumentPicker, DocumentPicker>
    with $Provider<DocumentPicker> {
  DocumentPickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'documentPickerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$documentPickerHash();

  @$internal
  @override
  $ProviderElement<DocumentPicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DocumentPicker create(Ref ref) {
    return documentPicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DocumentPicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DocumentPicker>(value),
    );
  }
}

String _$documentPickerHash() => r'c769246834bb88a93ee5294e623b36a917d50f52';

@ProviderFor(incomingFiles)
final incomingFilesProvider = IncomingFilesProvider._();

final class IncomingFilesProvider
    extends $FunctionalProvider<IncomingFiles, IncomingFiles, IncomingFiles>
    with $Provider<IncomingFiles> {
  IncomingFilesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'incomingFilesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$incomingFilesHash();

  @$internal
  @override
  $ProviderElement<IncomingFiles> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IncomingFiles create(Ref ref) {
    return incomingFiles(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IncomingFiles value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IncomingFiles>(value),
    );
  }
}

String _$incomingFilesHash() => r'dfbfea921fe65987c684fcdae406cdd81b9f0563';

/// Each file another app hands over: first the one the app was launched
/// with, if any, then those that arrive while it runs.

@ProviderFor(incomingFile)
final incomingFileProvider = IncomingFileProvider._();

/// Each file another app hands over: first the one the app was launched
/// with, if any, then those that arrive while it runs.

final class IncomingFileProvider
    extends
        $FunctionalProvider<
          AsyncValue<IncomingFile>,
          IncomingFile,
          Stream<IncomingFile>
        >
    with $FutureModifier<IncomingFile>, $StreamProvider<IncomingFile> {
  /// Each file another app hands over: first the one the app was launched
  /// with, if any, then those that arrive while it runs.
  IncomingFileProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'incomingFileProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$incomingFileHash();

  @$internal
  @override
  $StreamProviderElement<IncomingFile> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<IncomingFile> create(Ref ref) {
    return incomingFile(ref);
  }
}

String _$incomingFileHash() => r'f399024990c4a602ea7a2b30478f1d81265d1a4f';

/// Directory inside application support that holds the stored copies.
/// Overridden in `main` once the platform path is known.

@ProviderFor(recentsDirectory)
final recentsDirectoryProvider = RecentsDirectoryProvider._();

/// Directory inside application support that holds the stored copies.
/// Overridden in `main` once the platform path is known.

final class RecentsDirectoryProvider
    extends $FunctionalProvider<Directory, Directory, Directory>
    with $Provider<Directory> {
  /// Directory inside application support that holds the stored copies.
  /// Overridden in `main` once the platform path is known.
  RecentsDirectoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentsDirectoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentsDirectoryHash();

  @$internal
  @override
  $ProviderElement<Directory> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Directory create(Ref ref) {
    return recentsDirectory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Directory value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Directory>(value),
    );
  }
}

String _$recentsDirectoryHash() => r'cfd89e73dc6572b682bdf205d2ed83ded3ccb59c';

@ProviderFor(recentsRepository)
final recentsRepositoryProvider = RecentsRepositoryProvider._();

final class RecentsRepositoryProvider
    extends
        $FunctionalProvider<
          RecentsRepository,
          RecentsRepository,
          RecentsRepository
        >
    with $Provider<RecentsRepository> {
  RecentsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentsRepositoryHash();

  @$internal
  @override
  $ProviderElement<RecentsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecentsRepository create(Ref ref) {
    return recentsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecentsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecentsRepository>(value),
    );
  }
}

String _$recentsRepositoryHash() => r'e4a8ba5f4bff8adc381d7b361460afd3a6577571';

/// The recent files, most recently opened first.

@ProviderFor(Recents)
final recentsProvider = RecentsProvider._();

/// The recent files, most recently opened first.
final class RecentsProvider
    extends $AsyncNotifierProvider<Recents, List<RecentFile>> {
  /// The recent files, most recently opened first.
  RecentsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentsHash();

  @$internal
  @override
  Recents create() => Recents();
}

String _$recentsHash() => r'305e71a7d3643f722619dec40fefba042dbbb183';

/// The recent files, most recently opened first.

abstract class _$Recents extends $AsyncNotifier<List<RecentFile>> {
  FutureOr<List<RecentFile>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<RecentFile>>, List<RecentFile>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<RecentFile>>, List<RecentFile>>,
              AsyncValue<List<RecentFile>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
