import '../../../../core/errors/library_failure.dart';

const revisionFields = {
  'archived': 'lixeira',
  'tag': 'etiqueta',
  'position': 'posição',
};

Map<String, dynamic> revisionBase(Map<String, dynamic> row) => {
  'tag': row['tag'] ?? '',
  'position': row['position'] ?? '',
  'archived': row['archived'] ?? false,
};

/// Three-way comparison only for copy metadata. Never change a loan or shelf.
Map<String, dynamic> mergeRevision(
  Map<String, dynamic> base,
  Map<String, dynamic> local,
  Map<String, dynamic> remote,
) {
  final result = {...local, 'version': remote['version']};
  final conflicts = <String>[];
  for (final field in revisionFields.keys) {
    final original = base[field], mine = local[field], theirs = remote[field];
    if (mine == original) {
      result[field] = theirs;
    } else if (theirs != original && mine != theirs) {
      conflicts.add(revisionFields[field]!);
    }
  }
  if (conflicts.isNotEmpty) {
    throw LibraryFailure(
      'Dois aparelhos alteraram ${conflicts.join(" e ")}. A edição local continua pendente.',
      statusCode: 409,
    );
  }
  return result;
}

class RevisionConflict {
  RevisionConflict(this.operation, this.remote, this.title);
  final Map<String, dynamic> operation, remote;
  final String title;
  Map<String, dynamic> get local => operation['body'];
  Map<String, dynamic> get base => operation['base'];
  List<String> get fields => [
    for (final f in revisionFields.keys)
      if (local[f] != base[f] && remote[f] != base[f] && remote[f] != local[f])
        f,
  ];
  Map<String, dynamic> resolve(Map<String, bool> useLocal) {
    final chosen = {...local};
    for (final f in fields) {
      if (!useLocal.containsKey(f)) {
        throw const LibraryFailure('Escolha um valor para cada campo.');
      }
      if (!useLocal[f]!) chosen[f] = remote[f];
    }
    return mergeRevision(base, chosen, remote);
  }
}

/// Apply the server acknowledgement, then replay only fields the user changed
/// later. Replaying a whole queued body would resurrect pre-merge values.
Map<String, dynamic> confirmedCopy(
  Map<String, dynamic> copy,
  String id,
  Map<String, dynamic> confirmed,
  Iterable<Map<String, dynamic>> later,
) {
  final result = {...copy, ...revisionBase(confirmed)}..remove('digest');
  var version = (confirmed['version'] as int) + 1;
  for (final op in later) {
    final parts = (op['path'] as String).split('/');
    if (parts.length != 7 ||
        parts[3] != 'copies' ||
        parts[4] != id ||
        parts[5] != 'revisions') {
      continue;
    }
    final base = op['base'];
    final body = op['body'];
    for (final field in revisionFields.keys) {
      if (base == null || base[field] != body[field]) {
        result[field] = body[field];
      }
    }
    version++;
  }
  result['copyVersion'] = version;
  return result;
}
