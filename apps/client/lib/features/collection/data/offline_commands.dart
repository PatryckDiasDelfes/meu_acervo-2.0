part of 'offline_library.dart';

extension _OfflineCommands on OfflineLibrary {
  Future<Object?> _command(String path, List<String> parts, _Row body) async {
    if (parts.length == 4 &&
        parts.last == 'batch' &&
        (body['ids'] is! List ||
            (body['ids'] as List).isEmpty ||
            (body['ids'] as List).any((id) => id is! String))) {
      throw const LibraryFailure('Lote inválido.');
    }
    if (parts.length == 5 && parts[3] == 'registrations') {
      final quantity = body['quantity'];
      if (quantity is! int || quantity < 1 || quantity > 1000) {
        throw const LibraryFailure('Quantidade inválida.');
      }
    }
    _Row? result;
    await _locked(() async {
      if (_closed) throw const LibraryFailure('Conta desconectada.');
      if (parts.length == 4 && parts.last == 'batch') {
        final destination = body['destination'];
        final shelf = body['shelf'];
        if (!_collections.containsKey(destination) ||
            (shelf != null && _shelves[shelf]?['collection'] != destination)) {
          throw const LibraryFailure(
            'Confira o acervo e a estante de destino.',
          );
        }
      }
      _download = null;
      final queueLength = _queue.length;
      final registrationShelf = parts.length == 5 && parts[3] == 'registrations'
          ? body['initialShelf']
          : null;
      if (registrationShelf != null &&
          _shelves[registrationShelf]?['collection'] != parts[2]) {
        throw const LibraryFailure('Escolha uma estante deste acervo.');
      }
      final affected = <String>{
        if (parts.length >= 5 && parts[3] == 'copies') parts[4],
        if (parts.last == 'batch') ...List<String>.from(body['ids']),
        if (parts.length == 5 && parts[3] == 'registrations')
          for (int i = 1; i <= body['quantity']; i++) 'local-${parts.last}-$i',
        if (parts.length >= 5 && parts[3] == 'shelves')
          for (final row in _copies.values)
            if (row['shelfId'] == parts[4]) row['id'] as String,
      };
      final beforeShelves = Map.of(_shelves),
          beforeCopies = {for (final id in affected) id: _copies[id]},
          beforeEdition = _editions[body['editionId']],
          beforeCollections = Map.of(_collections);
      final coverCommand =
          path.startsWith('catalog/editions/') &&
          parts.length == 4 &&
          parts[3] == 'cover';
      if (coverCommand) {
        final encoded = body['data'];
        if (encoded is! String || encoded.isEmpty) {
          throw const LibraryFailure('Imagem de capa inválida.');
        }
        try {
          base64Decode(encoded);
        } on FormatException {
          throw const LibraryFailure('Imagem de capa inválida.');
        }
        result = {'saved': true, 'queued': true};
      } else if (path.startsWith('catalog/contributions/') &&
          parts.length == 3) {
        result = {
          ...body,
          'workId': parts.last,
          'id': body['editionId'],
          'isPrivate': true,
        };
        _editions[body['editionId']] = result!;
      } else if (path.startsWith('${OfflineLibrary.root}/') &&
          parts.length == 3) {
        _collections[parts.last] = {'id': parts.last, ...body};
      } else if (parts.length == 5 && parts[3] == 'registrations') {
        final e = _editions[body['editionId']];
        if (e == null) {
          throw const LibraryFailure('Atualize a edição antes de cadastrar.');
        }
        for (int i = 1; i <= body['quantity']; i++) {
          _remember({
            'collection': parts[2],
            'registrationId': parts.last,
            'id': 'local-${parts.last}-$i',
            'ordinal': i,
            if (registrationShelf != null) ...{
              'shelfId': registrationShelf,
              'shelf': _shelves[registrationShelf]!['name'],
            },
            'quantity': body['quantity'],
            'edition': e,
          });
        }
        result = {
          'copyIds': [
            for (int i = 1; i <= body['quantity']; i++)
              'local-${parts.last}-$i',
          ],
          'queued': true,
        };
      } else if (parts.length >= 5 && parts[3] == 'shelves') {
        final id = parts[4];
        final old = _shelves[id];
        result = {'id': id, 'collection': parts[2], 'name': body['name']};
        _shelves[id] = result!;
        if (old != null) {
          for (final c in _copies.values.toList()) {
            if (c['collection'] == parts[2] && c['shelfId'] == id) {
              _copies[c['id']] = {...c, 'shelf': body['name']};
            }
          }
        }
      } else if (parts.length == 6 && parts.last == 'location') {
        final c = _copies[parts[4]];
        final target = _shelves[body['shelfId']];
        if (c == null ||
            target == null ||
            c['collection'] != parts[2] ||
            target['collection'] != parts[2] ||
            c['shelfId'] != body['expectedShelfId'] ||
            c['loaned'] == true) {
          throw const LibraryFailure('Confira a localização ou o empréstimo.');
        }
        _copies[parts[4]] = {
          ...c,
          'shelfId': target['id'],
          'shelf': target['name'],
        };
        result = {'shelf': target, 'loaned': false};
      } else if (parts.length == 4 && parts.last == 'batch') {
        final ids = body['ids'] as List;
        if (ids.any(
          (id) =>
              _copies[id]?['collection'] != parts[2] ||
              _copies[id]?['loaned'] == true,
        )) {
          throw const LibraryFailure('Atualize a seleção.');
        }
        for (final id in ids) {
          _copies[id] = {
            ..._copies[id]!,
            'collection': body['destination'],
            'shelfId': body['shelf'],
            'shelf': _shelves[body['shelf']]?['name'],
          };
        }
      } else if (parts.length == 7 && parts[5] == 'revisions') {
        final row = _copies[parts[4]];
        if (row == null ||
            row['collection'] != parts[2] ||
            (row['copyVersion'] ?? 0) != body['version']) {
          throw const LibraryFailure('Atualize o exemplar.');
        }
        if (row['loaned'] == true && body['archived'] == true) {
          throw const LibraryFailure('Devolva o exemplar antes de removê-lo.');
        }
        _copies[parts[4]] = {
          ...row,
          'copyVersion': body['version'] + 1,
          'archived': body['archived'],
          'tag': body['tag'],
          'position': body['position'],
        };
      } else if (parts.length == 7 && parts[5] == 'inventory') {
        final copy = _copies[parts[4]];
        if (copy == null || copy['collection'] != parts[2]) {
          throw const LibraryFailure('Atualize o exemplar.');
        }
        _copies[parts[4]] = {
          ...copy,
          'inventory': body,
          'events': [
            {
              'day': DateTime.now().toIso8601String(),
              'origin': body['source'],
              'condition': body['condition'],
              'date': body['date'],
              'paid_value': body['paid'] / 100,
              'avg_value': body['value'] / 100,
            },
            ...?copy['events'] as List?,
          ],
        };
      } else if (parts.length == 7 && parts[5] == 'destination') {
        final copy = _copies[parts[4]];
        final destination = parts.last;
        if (copy == null ||
            copy['collection'] != parts[2] ||
            !_collections.containsKey(destination) ||
            destination == parts[2] ||
            copy['loaned'] == true) {
          throw const LibraryFailure(
            'Confira a origem, o destino e a disponibilidade do exemplar.',
          );
        }
        _copies[parts[4]] = {
          ...copy,
          'collection': destination,
          'shelf': null,
          'shelfId': null,
        };
      } else {
        throw const LibraryFailure('Ação indisponível offline.');
      }
      for (final id in [
        parts[2],
        body['destination'],
        if (parts.contains('destination')) parts.last,
      ]) {
        if (_collections.containsKey(id)) {
          _collections[id as String] = Map.of(_collections[id]!)
            ..remove('revision');
        }
      }
      _queue.add({
        if (parts.length == 7 && parts[5] == 'revisions')
          'base': revisionBase(beforeCopies[parts[4]]!),
        'path': path,
        'body': {
          ...body,
          if (parts.last == 'batch') ...{
            'operationId': const Uuid().v4(),
            'expectedShelves': [
              for (final id in body['ids']) beforeCopies[id]?['shelfId'] ?? '-',
            ],
          },
        },
      });
      if (registrationShelf != null) {
        // Store registration and all dependent shelf moves atomically.
        _queue.last['body'].remove('initialShelf');
        final ids = affected.toList();
        for (var i = 0; i < ids.length; i += 100) {
          final batch = ids.skip(i).take(100).toList();
          _queue.add({
            'path': '${OfflineLibrary.root}/${parts[2]}/batch',
            'body': {
              'ids': batch,
              'operationId': const Uuid().v4(),
              'expectedShelves': List.filled(batch.length, '-'),
              'destination': parts[2],
              'shelf': registrationShelf,
            },
          });
        }
      }
      try {
        final patch = <String, dynamic>{};
        void changed(
          String group,
          Map<String, Document> old,
          Map<String, Document> current,
        ) {
          current.forEach((id, row) {
            if (!identical(old[id], row)) patch['$group:$id'] = row;
          });
        }

        changed('collections', beforeCollections, _collections);
        for (final id in affected) {
          final row = _copies[id];
          if (row != null && !identical(row, beforeCopies[id])) {
            row.remove('digest');
            patch['copies:$id'] = row;
          }
        }
        changed('shelves', beforeShelves, _shelves);
        if (body['editionId'] != null) {
          final id = body['editionId'];
          patch['editions:$id'] = _editions[id];
        }
        await _save(patch);
        if (coverCommand) {
          try {
            final bytes = base64Decode(body['data'] as String);
            if (bytes.length <= 256 * 1024) {
              await _vault?.storeCover(parts[2], Uint8List.fromList(bytes));
            }
          } catch (_) {
            // The encrypted queue remains authoritative if cache storage fails.
          }
        }
      } catch (_) {
        _index.invalidate();
        _queue.removeRange(queueLength, _queue.length);
        _shelves
          ..clear()
          ..addAll(beforeShelves);
        for (final entry in beforeCopies.entries) {
          if (entry.value == null) {
            _copies.remove(entry.key);
          } else {
            _copies[entry.key] = entry.value!;
          }
        }
        _collections
          ..clear()
          ..addAll(beforeCollections);
        final editionId = body['editionId'];
        if (editionId is String) {
          if (beforeEdition == null) {
            _editions.remove(editionId);
          } else {
            _editions[editionId] = beforeEdition;
          }
        }
        rethrow;
      }
    });
    _signal();
    if (conflict == null) {
      unawaited(schedule?.call(owner));
      _schedule(1);
    }
    return result;
  }
}
