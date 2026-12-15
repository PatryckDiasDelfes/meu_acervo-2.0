/// Deterministic, non-destructive planning for guest-to-account reconciliation.
///
/// Bibliographic similarity is only a review hint. It must never collapse two
/// physical copies into one. Only a persisted origin mapping can prove that a
/// local copy was already imported for the current owner and destination.
enum ReconciliationDisposition {
  alreadyImported,
  candidateForReview,
  importNew,
  originConflict,
}

enum ReconciliationMatchReason {
  originMapping,
  editionId,
  isbn,
  titleAndAuthor,
}

class ReconciliationCopy {
  const ReconciliationCopy({
    required this.id,
    required this.editionId,
    this.isbn,
    required this.title,
    this.author,
  });

  final String id;
  final String editionId;
  final String? isbn;
  final String title;
  final String? author;
}

class ReconciliationCandidate {
  const ReconciliationCandidate({
    required this.copyId,
    required this.reason,
  });

  final String copyId;
  final ReconciliationMatchReason reason;
}

class ReconciliationDecision {
  const ReconciliationDecision({
    required this.ownerId,
    required this.localCopyId,
    required this.disposition,
    this.remoteCopyId,
    this.candidates = const [],
  });

  /// UUID of the authenticated account; never use an email as an owner key.
  final String ownerId;
  final String localCopyId;
  final ReconciliationDisposition disposition;
  final String? remoteCopyId;
  final List<ReconciliationCandidate> candidates;
}

class ReconciliationPlan {
  const ReconciliationPlan({
    required this.ownerId,
    required this.decisions,
  });

  final String ownerId;
  final List<ReconciliationDecision> decisions;

  int get alreadyImported => decisions
      .where(
        (item) =>
            item.disposition == ReconciliationDisposition.alreadyImported,
      )
      .length;
  int get needsReview => decisions
      .where(
        (item) =>
            item.disposition == ReconciliationDisposition.candidateForReview,
      )
      .length;
  int get newCopies => decisions
      .where(
        (item) =>
            item.disposition == ReconciliationDisposition.importNew,
      )
      .length;
  int get originConflicts => decisions
      .where(
        (item) =>
            item.disposition == ReconciliationDisposition.originConflict,
      )
      .length;
}

/// Plans a reconciliation for exactly one owner and one destination.
///
/// [importedOrigins] must be loaded from a server query scoped by both owner
/// and destination. This function deliberately does not treat ISBN, edition,
/// title or author as a unique physical-copy key.
ReconciliationPlan planGuestReconciliation({
  required String ownerId,
  required Iterable<ReconciliationCopy> localCopies,
  required Iterable<ReconciliationCopy> accountCopies,
  required Map<String, String> importedOrigins,
}) {
  final owner = ownerId.trim();
  if (owner.isEmpty) {
    throw ArgumentError.value(
      ownerId,
      'ownerId',
      'UUID do proprietário obrigatório.',
    );
  }

  final local = localCopies.toList(growable: false);
  final remote = accountCopies.toList(growable: false);
  final localIds = <String>{};
  final remoteById = <String, ReconciliationCopy>{};

  for (final copy in local) {
    if (copy.id.trim().isEmpty || !localIds.add(copy.id)) {
      throw ArgumentError(
        'O snapshot local contém IDs de exemplar vazios ou repetidos.',
      );
    }
  }
  for (final copy in remote) {
    if (copy.id.trim().isEmpty || remoteById.containsKey(copy.id)) {
      throw ArgumentError(
        'O snapshot da conta contém IDs de exemplar vazios ou repetidos.',
      );
    }
    remoteById[copy.id] = copy;
  }

  final decisions = <ReconciliationDecision>[];
  for (final copy in local) {
    final mappedId = importedOrigins[copy.id];
    if (mappedId != null) {
      final mapped = remoteById[mappedId];
      final valid = mapped != null && mapped.editionId == copy.editionId;
      decisions.add(
        ReconciliationDecision(
          ownerId: owner,
          localCopyId: copy.id,
          disposition: valid
              ? ReconciliationDisposition.alreadyImported
              : ReconciliationDisposition.originConflict,
          remoteCopyId: mappedId,
        ),
      );
      continue;
    }

    final candidates = <ReconciliationCandidate>[];
    for (final existing in remote) {
      final reason = _matchReason(copy, existing);
      if (reason != null) {
        candidates.add(
          ReconciliationCandidate(
            copyId: existing.id,
            reason: reason,
          ),
        );
      }
    }

    decisions.add(
      ReconciliationDecision(
        ownerId: owner,
        localCopyId: copy.id,
        disposition: candidates.isEmpty
            ? ReconciliationDisposition.importNew
            : ReconciliationDisposition.candidateForReview,
        candidates: List.unmodifiable(candidates),
      ),
    );
  }

  return ReconciliationPlan(
    ownerId: owner,
    decisions: List.unmodifiable(decisions),
  );
}

ReconciliationMatchReason? _matchReason(
  ReconciliationCopy local,
  ReconciliationCopy remote,
) {
  final localIsbn = _normalizeIsbn(local.isbn);
  final remoteIsbn = _normalizeIsbn(remote.isbn);
  if (localIsbn != null && localIsbn == remoteIsbn) {
    return ReconciliationMatchReason.isbn;
  }
  if (local.editionId.isNotEmpty && local.editionId == remote.editionId) {
    return ReconciliationMatchReason.editionId;
  }
  final localTitle = _normalizeText(local.title);
  final remoteTitle = _normalizeText(remote.title);
  final localAuthor = _normalizeText(local.author ?? '');
  final remoteAuthor = _normalizeText(remote.author ?? '');
  if (localTitle.isNotEmpty &&
      localAuthor.isNotEmpty &&
      localTitle == remoteTitle &&
      localAuthor == remoteAuthor) {
    return ReconciliationMatchReason.titleAndAuthor;
  }
  return null;
}

String? _normalizeIsbn(String? value) {
  final normalized = (value ?? '')
      .replaceAll(RegExp(r'[^0-9Xx]'), '')
      .toUpperCase();
  return normalized.isEmpty ? null : normalized;
}

String _normalizeText(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
