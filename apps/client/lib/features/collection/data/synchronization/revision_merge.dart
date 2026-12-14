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
