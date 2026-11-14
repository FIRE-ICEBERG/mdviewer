import 'dart:io';

import 'package:mdviewer/core/preferences.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/document_picker.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/data/recents_repository.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_providers.g.dart';

@riverpod
DocumentPicker documentPicker(Ref ref) => const DocumentPicker();

@Riverpod(keepAlive: true)
IncomingFiles incomingFiles(Ref ref) => const IncomingFiles();

/// Each file another app hands over: first the one the app was launched
/// with, if any, then those that arrive while it runs.
@Riverpod(keepAlive: true)
Stream<IncomingFile> incomingFile(Ref ref) async* {
  final channel = ref.watch(incomingFilesProvider);
  final initial = await channel.initialFile();
  if (initial != null) yield initial;
  yield* channel.opened;
}

/// Directory inside application support that holds the stored copies.
/// Overridden in `main` once the platform path is known.
@Riverpod(keepAlive: true)
Directory recentsDirectory(Ref ref) =>
    throw UnimplementedError('recentsDirectoryProvider must be overridden');

@Riverpod(keepAlive: true)
RecentsRepository recentsRepository(Ref ref) => RecentsRepository(
  ref.watch(sharedPreferencesProvider),
  ref.watch(recentsDirectoryProvider),
);

/// The recent files, most recently opened first.
@Riverpod(keepAlive: true)
class Recents extends _$Recents {
  RecentsRepository get _repository => ref.read(recentsRepositoryProvider);

  @override
  Future<List<RecentFile>> build() =>
      ref.watch(recentsRepositoryProvider).load();

  /// Copies [source] into app storage and lists it first.
  ///
  /// On failure nothing is stored and the list is left as it was.
  Future<Result<RecentFile>> importFile(DocumentSource source) async {
    // The first load deletes stored copies the index does not list; a copy
    // written while it runs would be taken for one of them.
    await future;
    switch (await _repository.store(source)) {
      case Err(:final failure):
        return Err(failure);
      case Ok(:final value):
        final file = RecentFile(
          id: value.id,
          name: source.name,
          sizeBytes: value.sizeBytes,
          openedAt: DateTime.now(),
        );
        await _putFirst(file);
        return Ok(file);
    }
  }

  /// Marks [file] as opened just now.
  Future<void> touch(RecentFile file) => _putFirst(
    RecentFile(
      id: file.id,
      name: file.name,
      sizeBytes: file.sizeBytes,
      openedAt: DateTime.now(),
    ),
  );

  Future<void> _putFirst(RecentFile file) async {
    final update = touchRecent(await future, file);
    state = AsyncData(update.files);
    // Index first: if the app dies in between, an unlisted copy is cleaned up
    // at the next launch, while a listed copy that is gone would be lost.
    await _repository.save(update.files);
    await _repository.delete(update.evicted);
  }

  /// Removes [file] from the list and deletes its stored copy.
  Future<void> remove(RecentFile file) async {
    // Updated synchronously: a dismissed list row must be gone from the list
    // by the next frame.
    final files = removeRecent(state.value ?? const [], file.id);
    state = AsyncData(files);
    await _repository.save(files);
    await _repository.delete([file]);
  }
}
