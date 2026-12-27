part of 'offline_library.dart';

extension _OfflineSync on OfflineLibrary {
  bool get _canPull => !_closed && !_paused && pending == 0;

  Future<Map<String, _Row>?> _downloadPages(
    String collection,
    String revision,
  ) async {
    if (_download?.revision != revision ||
        _download?.collection != collection) {
      _download = CopyDownload(collection, revision);
    }
    final download = _download!;
    final start = downloaded;
    if (!await download.fetch(
      remote,
      _copies,
      () => !_canPull,
      (count) {
        downloaded = start + count;
        _signal();
      },
      restore: (seq) async {
        _Row? page;
        await _locked(() async {
          if (_canPull) {
            _syncStage = _SyncStage.localStorage;
            page = await _vault?.stagedPage(download.scope, seq);
            _syncStage = _SyncStage.remoteRefresh;
          }
        });
        return page;
      },
      save: (seq, page) => _locked(() async {
        if (_canPull && identical(download, _download)) {
          _syncStage = _SyncStage.localStorage;
          await _vault?.stagePage(download.scope, seq, page);
          _syncStage = _SyncStage.remoteRefresh;
        }
      }),
    )) {
      return null;
    }

    _download = null;
    return download.rows;
  }

  Future<void> _synchronize() async {
    if (_closed || syncing) return;
    syncing = true;
    _syncFailure = null;
    _activeSyncOperation = null;
    _syncStage = _SyncStage.localStorage;
    _review = null;
    _coverConflict = null;
    downloaded = 0;
    retrySeconds = null;
    syncError = null;
    _rejectedMove = false;
    conflict = null;
    _timer?.cancel();
    await _recordSyncAttempt();
    _signal();
    try {
      _syncStage = _SyncStage.localStorage;
      await open();
      _syncStage = _SyncStage.queue;
      if (_closed) return;
      await _locked(() async {
        if (_closed || !_checkpointPending) return;
        _syncStage = _SyncStage.localStorage;
        await _vault?.checkpoint(discardDownloadPages: true);
        _checkpointPending = false;
        _syncStage = _SyncStage.queue;
      });
      final elapsed = Stopwatch()..start();
      final rebased = <String>{};
      while (!_closed && !_paused && _queue.isNotEmpty) {
        if (background && elapsed.elapsedMilliseconds > 2500) return;
        final op = _queue.first;
        final path = op['path'] as String;
        final body = op['body'] as _Row;
        final parts = path.split('/');
        _activeSyncOperation = SyncOperation.fromPath(path);
        _syncStage = _SyncStage.queue;
        final isCover = _activeSyncOperation == SyncOperation.updateCover;
        if (isCover) {
          parts[2] = _resolve(parts[2]);
        }
        if (parts.length >= 6 && parts[3] == 'copies') {
          parts[4] = _resolve(parts[4]);
        }
        Object? response;
        try {
          response = await remote.request(
            parts.join('/'),
            timeout: Duration(seconds: background ? 4 : 15),
            body: {
              ...body,
              if (isCover && body['expectedVersion'] == null)
                'expectedVersion': 'unknown',
              if (body['ids'] != null)
                'ids': [for (final id in body['ids']) _resolve(id)],
              if (body['items'] != null)
                'items': [
                  for (final item in body['items'])
                    {...item, 'id': _resolve(item['id'] as String)},
                ],
            },
          );
        } on LibraryFailure catch (failure) {
          final current = failure.current;
          if (isCover && current?['coverVersion'] is String) {
            _coverConflict = (
              operation: op,
              version: current!['coverVersion'] as String,
            );
          }
          if (_closed ||
              current == null ||
              op['base'] == null ||
              !rebased.add(path) ||
              current['version'] is! int ||
              current['version'] <= body['version'] ||
              current['tag'] is! String ||
              current['position'] is! String ||
              current['archived'] is! bool) {
            rethrow;
          }
          final item = RevisionConflict(
            op,
            current,
            _copies[path.split('/')[4]]?['edition']?['title'] ??
                'Revisar exemplar',
          );
          if (item.fields.isNotEmpty) _review = item;
          final merged = mergeRevision(item.base, item.local, current);
          _syncStage = _SyncStage.localStorage;
          await _replaceRevision(op, merged, current);
          _syncStage = _SyncStage.queue;
          continue;
        }
        if (isCover && (response is! Map || response['saved'] != true)) {
          throw const LibraryFailure(
            'O servidor não confirmou a gravação da capa.',
          );
        }
        if (_closed) return;
        await _locked(() async {
          if (_closed) return;
          if (_queue.isEmpty || !identical(_queue.first, op)) {
            throw const LibraryFailure(
              'A fila mudou. Confira a sincronização.',
            );
          }
          final patch = <String, dynamic>{};
          final previous = <String, _Row>{};
          if (parts.length == 7 &&
              parts[3] == 'copies' &&
              parts[5] == 'revisions') {
            final id = path.split('/')[4];
            final copy = _copies[id];
            if (copy != null) {
              previous[id] = copy;
              _copies[id] = confirmedCopy(copy, id, body, _queue.skip(1));
              patch['copies:$id'] = _copies[id];
            }
          }
          if (path.contains('/registrations/')) {
            final ids = (response as _Row)['copyIds'] as List?;
            if (ids == null || ids.length != body['quantity']) {
              throw const LibraryFailure(
                'Atualize a API para continuar a sincronização.',
                statusCode: 409,
              );
            }
            for (int i = 0; i < ids.length; i++) {
              final local = 'local-${parts.last}-${i + 1}';
              final copy = _copies[local];
              if (copy != null) {
                previous[local] = copy;
                _copies[local] = {...copy, 'serverId': ids[i]};
                patch['copies:$local'] = _copies[local];
              }
            }
          }
          _queue.removeAt(0);
          try {
            _syncStage = _SyncStage.localStorage;
            if (isCover) {
              final data = body['data'];
              final image = data is String
                  ? await compute(base64Decode, data)
                  : null;
              await storeCover('copy:${parts[2]}', image);
              final version = (response as Map)['version'];
              if (version is String) {
                await storeCover(
                  'copy-version:${parts[2]}',
                  Uint8List.fromList(utf8.encode(version)),
                );
              }
            }
            await _save(patch);
            if (previous.isNotEmpty) revision++;
          } catch (_) {
            _index.invalidate();
            _copies.addAll(previous);
            _queue.insert(0, op);
            rethrow;
          }
        });
        _syncStage = _SyncStage.queue;
        _activeSyncOperation = null;
      }
      if (background || !_canPull) return;
      unawaited(cancel?.call(owner));

      _syncStage = _SyncStage.remoteRefresh;
      _activeSyncOperation = SyncOperation.refreshServer;
      final snapshot = await LibraryPull(remote, OfflineLibrary.root).fetch(
        collections: _collections,
        copies: _copies,
        previousShelves: _shelves,
        cancelled: () => !_canPull,
        downloadPages: _downloadPages,
      );
      if (!_canPull) return;
      if (snapshot == null) {
        _syncStage = _SyncStage.queue;
        _activeSyncOperation = null;
        await _recordSuccessfulSync();
        _failures = 0;
        offline = false;
        return;
      }

      final list = snapshot.manifest;
      _syncStage = _SyncStage.localStorage;
      final fresh = snapshot.copies;
      final shelves = snapshot.shelves;
      await _locked(() async {
        if (!_canPull) return;
        final collections = {
          for (final a in list) a['id'] as String: a as _Row,
        };
        final editions = {..._editions};
        for (final row in fresh.values) {
          final edition = row['edition'] as _Row;
          editions[edition['id']] = edition;
        }
        if (list.isEmpty) await _vault?.checkpoint();
        await _save(null, {
          'collections': collections.values.toList(),
          'copies': fresh.values.toList(),
          'editions': editions.values.toList(),
          'shelves': shelves.values.toList(),
          'queue': _queue,
          'collector': collector,
          'device': device,
        });
        _index.invalidate();
        _collections = collections;
        _copies = fresh;
        _shelves = shelves;
        _editions = editions;
        revision++;
        _checkpointPending = list.isNotEmpty;
        await _vault?.checkpoint(
          discardDownloadPages: true,
          preserveRecovery: list.isEmpty,
        );
        _checkpointPending = false;
      });
      if (!_canPull) return;
      _syncStage = _SyncStage.queue;
      _activeSyncOperation = null;
      await _recordSuccessfulSync();
      _failures = 0;
      offline = false;
      conflict = null;
    } on LibraryFailure catch (e) {
      _recordSyncFailure(e);
      syncError = e.message;
      if ([400, 401, 403, 404, 409].contains(e.statusCode) ||
          e.kind == LibraryFailureKind.auth) {
        conflict = e.message;
        if (_syncStage == _SyncStage.queue &&
            pending > 0 &&
            [404, 409].contains(e.statusCode)) {
          final path = _queue.first['path'] as String;
          _rejectedMove =
              path.contains('/revisions/') ||
              path.endsWith('/location') ||
              path.endsWith('/batch') ||
              path.endsWith('/batch-condition') ||
              path.endsWith('/batch-series-metadata') ||
              path.contains('/destination/');
        }
      }
      offline = true;
    } catch (error) {
      _recordSyncFailure(error);
      syncError = 'Falha ao atualizar os dados. Tente sincronizar novamente.';
      offline = true;
    } finally {
      syncing = false;
      _signal();
      if (!_closed && conflict == null) {
        if (offline) {
          if (_failures < 6) _failures++;
          retrySeconds = 2 << _failures;
          _schedule(retrySeconds!);
          _signal();
        } else if (pending > 0) {
          _schedule(1);
        }
      }
    }
  }

  void _recordSyncFailure(Object error) {
    final refreshing = _syncStage == _SyncStage.remoteRefresh;
    final storage = _syncStage == _SyncStage.localStorage;
    final operation = refreshing
        ? SyncOperation.refreshServer
        : storage && _activeSyncOperation == null
        ? SyncOperation.saveLocal
        : _activeSyncOperation ?? SyncOperation.unknown;
    _syncFailure = SyncFailureDetails.fromError(
      error,
      operation: operation,
      storageFailure: storage,
      remoteRefresh: refreshing,
    );
  }
}
