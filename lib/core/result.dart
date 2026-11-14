/// Outcome of an operation that reports failure as a value instead of
/// throwing.
sealed class Result<T> {
  const new();
}

final class Ok<T> extends Result<T> {
  const new(this.value);

  final T value;
}

final class Err<T> extends Result<T> {
  const new(this.failure);

  final AppFailure failure;
}

/// Why a document could not be opened.
sealed class AppFailure {
  const new();
}

final class FileTooLarge extends AppFailure {
  const new({required this.limitBytes, this.sizeBytes});

  /// Null when the platform could not tell how large the file is.
  final int? sizeBytes;
  final int limitBytes;
}

final class FileUnreadable extends AppFailure {
  const new();
}

final class UnsupportedFileType extends AppFailure {
  const new();
}

/// The file is password-protected and cannot be opened without one.
final class FileProtected extends AppFailure {
  const new();
}
