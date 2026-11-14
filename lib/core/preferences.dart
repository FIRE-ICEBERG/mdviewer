import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferences.g.dart';

/// Loads the app's preferences into memory. Call once before `runApp`, so
/// the first frame already has the stored theme and settings.
Future<SharedPreferencesWithCache> loadPreferences() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );

/// The loaded preferences. Overridden with the real instance in `main` and
/// with an in-memory one in tests.
@Riverpod(keepAlive: true)
SharedPreferencesWithCache sharedPreferences(Ref ref) =>
    throw UnimplementedError('sharedPreferencesProvider must be overridden');
