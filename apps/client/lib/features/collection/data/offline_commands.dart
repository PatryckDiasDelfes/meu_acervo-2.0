part of 'offline_library.dart';

extension _OfflineCommands on OfflineLibrary {
  Future<_Row> _queueCover(String path, String id, _Row body) async {
    await _locked(() async {
      if (_closed) throw const LibraryFailure('Conta desconectada.');
      if (id.startsWith('local-') && !_copies.containsKey(id)) {
        throw const LibraryFailure('Exemplar indisponível.');
      }
      final previous = List<_Row>.of(_queue);
      final inFlight = syncing ? _queue.firstOrNull : null;
      final coverPath = 'collection/copies/$id/cover';
      _queue.removeWhere(
        (operation) =>
            !identical(operation, inFlight) &&
            (operation['path'] == coverPath ||
                operation['path'] == '$coverPath/remove'),
      );
      _queue.add({'path': path, 'body': Map.of(body)});
      try {
        await _save({});
      } catch (_) {
        _queue
          ..clear()
          ..addAll(previous);
        rethrow;
      }
    });
    _signal();
    if (!background) unawaited(schedule?.call(owner));
    _schedule(0);
    return {'queued': true};
  }

  Future<Map<String, String>> _tagCopies(
    String collection,
    Map<String, String> tags,
    String? expected,
  ) async {
    if (_closed) throw const LibraryFailure('Conta desconectada.');
    final previous = <String, _Row>{};
    final updates = <String, _Row>{};
    final operations = <_Row>[];
    for (final entry in tags.entries) {
      final row = _copies[entry.key];
      if (row == null ||
          row['collection'] != collection ||
          row['archived'] == true ||
          (expected != null && (row['tag'] ?? '') != expected)) {
        throw const LibraryFailure('Atualize a seleção e as etiquetas.');
      }
      if (entry.value.length > 120) {
        throw const LibraryFailure('Use até 120 caracteres na etiqueta.');
      }
      previous[entry.key] = row;
      if ((row['tag'] ?? '') == entry.value) continue;
      final version = (row['copyVersion'] as int?) ?? 0;
      updates[entry.key] = {
        ...row,
        'copyVersion': version + 1,
        'tag': entry.value,
      }..remove('digest');
      operations.add({
        'base': revisionBase(row),
        'path':
            '${OfflineLibrary.root}/$collection/copies/${entry.key}/revisions/${const Uuid().v4()}',
        'body': {
          'version': version,
          'tag': entry.value,
          'device': device,
          'archived': false,
          'position': row['position'] ?? '',
        },
      });
    }
    if (updates.isNotEmpty) {
      _download = null;
      final queueLength = _queue.length;
      final oldCollection = _collections[collection];
      _copies.addAll(updates);
      if (oldCollection != null) {
        _collections[collection] = Map.of(oldCollection)..remove('revision');
      }
      _queue.addAll(operations);
      try {
        await _save({
          for (final entry in updates.entries)
            'copies:${entry.key}': entry.value,
          if (oldCollection != null)
            'collections:$collection': _collections[collection],
        });
        revision++;
      } catch (_) {
        _copies.addAll(previous);
        if (oldCollection != null) _collections[collection] = oldCollection;
        _queue.removeRange(queueLength, _queue.length);
        _index.invalidate();
        rethrow;
      }
    }
    return {
      for (final row in previous.entries)
        row.key: (row.value['tag'] as String?) ?? '',
    };
  }

  Future<Object?> _command(String path, List<String> parts, _Row body) async {
    if (parts.length == 4 &&
        parts.last == 'batch' &&
        (body['ids'] is! List ||
            (body['ids'] as List).isEmpty ||
            (body['ids'] as List).any((id) => id is! String))) {
      throw const LibraryFailure('Lote inválido.');
    }
    if (parts.length == 4 &&
        parts.last == 'batch-series-metadata' &&
        (body['items'] is! List ||
            (body['items'] as List).isEmpty ||
            (body['items'] as List).length > 100 ||
            (body['items'] as List).any(
              (item) =>
                  item is! Map ||
                  item['id'] is! String ||
                  item['series'] is! String ||
                  item['volume'] is! int ||
                  item['total'] is! int ||
                  item['expectedVersion'] is! int,
            ))) {
      throw const LibraryFailure('Edição de série inválida.');
    }
    if (parts.length == 4 &&
        parts.last == 'batch-condition' &&
        (body['items'] is! List ||
            (body['items'] as List).isEmpty ||
            (body['items'] as List).length > 100 ||
            (body['items'] as List).any(
              (item) =>
                  item is! Map ||
                  item['id'] is! String ||
                  item['condition'] is! String ||
                  item['expectedCondition'] is! String,
            ))) {
      throw const LibraryFailure('Edição em massa inválida.');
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
        if (parts.last == 'batch-condition')
          for (final item in body['items'] as List)
            (item as Map)['id'] as String,
        if (parts.last == 'batch-series-metadata')
          for (final item in body['items'] as List)
            (item as Map)['id'] as String,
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
      if (path.startsWith('catalog/contributions/') && parts.length == 3) {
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
      } else if (parts.length >= 5 && parts[3] == 'shelves') {
        final id = parts[4];
        final old = _shelves[id];
        if (parts.length == 6 && parts.last == 'remove') {
          if (old != null && old['collection'] != parts[2]) {
            throw const LibraryFailure('Estante indisponível neste acervo.');
          }
          _shelves.remove(id);
          for (final copyId in affected) {
            final row = _copies[copyId]!;
            if (row['collection'] == parts[2]) {
              _copies[copyId] = {...row, 'shelf': null, 'shelfId': null}
                ..remove('digest');
            }
          }
          result = {'removed': true};
        } else {
          result = {'id': id, 'collection': parts[2], 'name': body['name']};
          _shelves[id] = result!;
        }
        if (old != null && parts.last != 'remove') {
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
          throw const LibraryFailure(
            'Confira a localização ou o empréstimo.',
            statusCode: 409,
          );
        }
        _copies[parts[4]] = {
          ...c,
          'shelfId': target['id'],
          'shelf': target['name'],
        };
        result = {'shelf': target, 'loaned': false};
      } else if (parts.length == 4 && parts.last == 'batch-series-metadata') {
        final items = body['items'] as List;
        final ids = <String>{};
        final versions = <_Row>[];
        for (final raw in items) {
          final item = raw as Map;
          final id = item['id'] as String;
          final copy = _copies[id];
          final inventory = copy?['inventory'] as _Row? ?? {};
          final series = (item['series'] as String).trim();
          final volume = item['volume'] as int;
          final total = item['total'] as int;
          if (!ids.add(id) ||
              copy == null ||
              copy['collection'] != parts[2] ||
              copy['archived'] == true ||
              (inventory['metadataVersion'] ?? 0) != item['expectedVersion'] ||
              (series.isEmpty
                  ? volume != 0 || total != 0
                  : volume < 1 ||
                        volume > 10000 ||
                        total < 0 ||
                        total > 10000 ||
                        (total > 0 && total < volume))) {
            throw const LibraryFailure(
              'Os metadados mudaram ou a seleção não pertence a este acervo. Atualize e tente novamente.',
              statusCode: 409,
            );
          }
          versions.add({'id': id, 'version': item['expectedVersion'] + 1});
        }
        for (final raw in items) {
          final item = raw as Map;
          final id = item['id'] as String;
          final copy = _copies[id]!;
          _copies[id] = {
            ...copy,
            'inventory': {
              ...?copy['inventory'] as _Row?,
              'series': (item['series'] as String).trim(),
              'volume': item['volume'],
              'total': item['total'],
              'metadataVersion': item['expectedVersion'] + 1,
            },
          };
        }
        result = {
          'updated': items.length,
          'items': versions,
          'replayed': false,
        };
      } else if (parts.length == 4 && parts.last == 'batch-condition') {
        final items = body['items'] as List;
        final ids = <String>{};
        for (final raw in items) {
          final item = raw as Map;
          final id = item['id'] as String;
          final condition = item['condition'] as String;
          final expected = item['expectedCondition'] as String;
          final copy = _copies[id];
          if (!ids.add(id) ||
              condition.length > 80 ||
              copy == null ||
              copy['collection'] != parts[2] ||
              (copy['inventory']?['condition'] ?? '') != expected ||
              copy['loaned'] == true) {
            throw const LibraryFailure(
              'A seleção mudou ou contém exemplar emprestado. Atualize e tente novamente.',
            );
          }
        }
        for (final raw in items) {
          final item = raw as Map;
          final id = item['id'] as String;
          final copy = _copies[id]!;
          _copies[id] = {
            ...copy,
            'inventory': {
              ...?copy['inventory'] as Map<String, dynamic>?,
              'condition': item['condition'],
            },
            'events': [
              {
                'day': DateTime.now().toIso8601String(),
                'condition': item['condition'],
                'origin': copy['inventory']?['source'] ?? '',
                'date': copy['inventory']?['date'] ?? '',
                'paid_value': (copy['inventory']?['paid'] ?? 0) / 100,
                'avg_value': (copy['inventory']?['value'] ?? 0) / 100,
                'paidCurrency': copy['inventory']?['paidCurrency'] ?? 'BRL',
                'valueCurrency': copy['inventory']?['valueCurrency'] ?? 'BRL',
              },
              ...?copy['events'] as List?,
            ],
          };
        }
      } else if (parts.length == 4 && parts.last == 'batch') {
        final ids = body['ids'] as List;
        final expected = body['expectedShelves'];
        if (expected != null &&
            (expected is! List ||
                expected.length != ids.length ||
                Iterable<int>.generate(ids.length).any(
                  (i) => (_copies[ids[i]]?['shelfId'] ?? '-') != expected[i],
                ))) {
          throw const LibraryFailure('A estante mudou. Atualize a seleção.');
        }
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
        final previousInventory = copy['inventory'] as _Row? ?? {};
        final currentMetadataVersion =
            previousInventory['metadataVersion'] as int? ?? 0;
        final seriesChanged =
            (previousInventory['series'] ?? '') != body['series'] ||
            (previousInventory['volume'] ?? 0) != body['volume'] ||
            (previousInventory['total'] ?? 0) != body['total'];
        final expectedMetadataVersion = body['expectedMetadataVersion'] as int?;
        final staleSeries = expectedMetadataVersion == null
            ? currentMetadataVersion > 0 && seriesChanged
            : expectedMetadataVersion != currentMetadataVersion;
        if (staleSeries) {
          throw const LibraryFailure(
            'Os metadados da série mudaram. Atualize o exemplar.',
            statusCode: 409,
          );
        }
        final nextMetadataVersion =
            currentMetadataVersion + (seriesChanged ? 1 : 0);
        final savedInventory = Map<String, dynamic>.from(body)
          ..remove('expectedMetadataVersion')
          ..['metadataVersion'] = nextMetadataVersion
          ..['paidCurrency'] =
              body['paidCurrency'] ?? previousInventory['paidCurrency'] ?? 'BRL'
          ..['valueCurrency'] =
              body['valueCurrency'] ??
              previousInventory['valueCurrency'] ??
              'BRL';
        _copies[parts[4]] = {
          ...copy,
          'inventory': savedInventory,
          'events': [
            {
              'day': DateTime.now().toIso8601String(),
              'origin': body['source'],
              'condition': body['condition'],
              'date': body['date'],
              'paid_value': body['paid'] / 100,
              'avg_value': body['value'] / 100,
              'paidCurrency': savedInventory['paidCurrency'],
              'valueCurrency': savedInventory['valueCurrency'],
            },
            ...?copy['events'] as List?,
          ],
        };
        result = {'id': parts.last, 'metadataVersion': nextMetadataVersion};
      } else if (parts.length == 7 && parts[5] == 'destination') {
        final copy = _copies[parts[4]];
        if (copy == null || copy['collection'] != parts[2]) {
          throw const LibraryFailure('Atualize o exemplar.');
        }
        _copies[parts[4]] = {
          ...copy,
          'collection': parts.last,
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
        await _save(
          parts.length == 6 && parts[3] == 'shelves' && parts.last == 'remove'
              ? null
              : patch,
        );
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
