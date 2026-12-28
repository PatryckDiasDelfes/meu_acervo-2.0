enum LibraryFailureKind { network, auth }

class LibraryFailure implements Exception {
  const LibraryFailure(
    this.message, {
    this.statusCode,
    this.kind,
    this.current,
    this.validationIssues = const [],
  });

  final List<String> validationIssues;
  final Map<String, dynamic>? current;
  final String message;
  final int? statusCode;
  final LibraryFailureKind? kind;
}
