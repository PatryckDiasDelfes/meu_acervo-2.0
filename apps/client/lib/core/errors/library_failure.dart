enum LibraryFailureKind { network, auth }

class LibraryFailure implements Exception {
  const LibraryFailure(
    this.message, {
    this.statusCode,
    this.kind,
    this.current,
  });

  final Map<String, dynamic>? current;
  final String message;
  final int? statusCode;
  final LibraryFailureKind? kind;
}
