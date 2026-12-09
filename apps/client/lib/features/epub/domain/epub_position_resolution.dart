/// Result of reconciling a local EPUB position with its cloud copy.
class EpubPositionResolution {
  const EpubPositionResolution({
    required this.position,
    required this.shouldUpload,
  });

  final Map<String, dynamic> position;
  final bool shouldUpload;
}

/// Resolves the newest valid reading position without throwing on legacy data.
EpubPositionResolution resolveEpubPosition({
  required Map<String, dynamic> local,
  Map<String, dynamic>? remote,
}) {
  final localTime = _parseTimestamp(local['positionChangedAt']);
  final remoteTime = _parseTimestamp(remote?['changed_at']);

  if (remote != null &&
      remoteTime != null &&
      (localTime == null || remoteTime.isAfter(localTime))) {
    return EpubPositionResolution(
      position: {
        ...local,
        'cfi': remote['cfi'],
        'progress': remote['progress'],
        'positionChangedAt': remote['changed_at'],
      },
      shouldUpload: false,
    );
  }

  if (localTime == null &&
      remoteTime == null &&
      local['cfi'] is String &&
      (local['cfi'] as String).isNotEmpty) {
    final legacy = {
      ...local,
      'positionChangedAt': '1970-01-01T00:00:00Z',
    };
    return EpubPositionResolution(position: legacy, shouldUpload: true);
  }

  final localIsNewer =
      localTime != null &&
      (remoteTime == null || localTime.isAfter(remoteTime));

  return EpubPositionResolution(
    position: local,
    shouldUpload: localIsNewer,
  );
}

DateTime? _parseTimestamp(Object? value) {
  if (value is! String || value.isEmpty) return null;
  try {
    return DateTime.parse(value).toUtc();
  } on FormatException {
    return null;
  }
}
