import 'local/copy_pages.dart' show CopyPages, LibraryBrowse;
import 'synchronization/revision_merge.dart';
import 'synchronization/copy_download.dart';
import 'local/stub.dart' if (dart.library.io) 'local/native.dart';
import 'local/vault.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/library_failure.dart';
import '../../../core/network/acervo_api.dart';

typedef _Row = Map<String, dynamic>;

/// Compara o documento completo antes de descartar a cópia legada do Hive.
/// A ordem das linhas não é significativa; a ordem da fila de operações é.
bool isEquivalentLibraryDocument(
  Map<String, dynamic> actual,
  Map<String, dynamic> expected,
) {
  const groups = ['collections', 'copies', 'editions', 'shelves'];
  for (final group in groups) {
    final left = _rowSignatures(actual[group]);
    final right = _rowSignatures(expected[group]);
    if (left == null || right == null || !listEquals(left, right)) {
      return false;
    }
  }
  if (jsonEncode(actual['queue']) != jsonEncode(expected['queue'])) {
    return false;
  }
  for (final key in ['collector', 'device']) {
    if (jsonEncode(actual[key]) != jsonEncode(expected[key])) return false;
  }
  return true;
}

List<String>? _rowSignatures(Object? value) {
  if (value == null) return <String>[];
  if (value is! List) return null;
  try {
    final signatures = value.map((row) {
      if (row is! Map) throw const FormatException('Linha inválida');
      return jsonEncode(row);
    }).toList();
    signatures.sort();
    return signatures;
  } catch (_) {
    return null;
  }
}

String _encode(_Row data) => jsonEncode(data);
_Row _decode(String data) => jsonDecode(data) as _Row;

// Only allow replay of explicitly supported operations with stable identities.
class OfflineLibrary extends ChangeNotifier implements AcervoApi {
  OfflineLibrary(
    this.remote,
    this.owner, {
    this.background = false,
    this.browseByTitle = false,
    this.schedule,
    this.cancel,
    this.vaultFactory,
  });
  final Future<LibraryVault> Function()? vaultFactory;
  final Future<void> Function(String owner)? cancel;
  final bool background, browseByTitle;
  final browse = LibraryBrowse();
  Iterable<String> shelfNames(String? id) =>
      _shelves.values
          .where((row) => row['collection'] == id)
          .map((row) => row['name'] as String)
          .toSet()
          .toList()
        ..sort();

  final Future<void> Function(String owner)? schedule;
  LibraryVault? _vault;

  Future<Uint8List?> readCover(String id) async => _vault?.readCover(id);
  Future<void> storeCover(String id, Uint8List? bytes) async {
    await _vault?.storeCover(id, bytes);
  }

  final AcervoApi remote;
  final String owner;
  late final Future<Box<String>> _storage = Hive.openBox<String>(
    'library_v1_$owner',
  );
  var _editions = <String, _Row>{};
  var _collections = <String, _Row>{};
  var _copies = <String, _Row>{};
  var _shelves = <String, _Row>{};
  final _queue = <_Row>[];
  Future<void>? _opening;
  Future<void> _serial = Future.value();
  Timer? _timer;
  DateTime? _lastRefresh;
  bool _paused = false;
  void pause() {
    _paused = true;
    _timer?.cancel();
  }

  void resume() {
    _paused = false;
    if (offline ||
        pending > 0 ||
        _lastRefresh == null ||
        DateTime.now().difference(_lastRefresh!).inMinutes >= 5) {
      unawaited(sync());
    }
  }

  RevisionConflict? _review;
  RevisionConflict? get review => syncing ? null : _review;

  Future<void> _replaceRevision(_Row op, _Row merged, _Row current) =>
      _locked(() async {
        if (_closed || _queue.isEmpty || !identical(_queue.first, op)) {
          throw const LibraryFailure('A fila mudou. Confira a sincronização.');
        }
        _queue[0] = {...op, 'body': merged, 'base': revisionBase(current)};
        try {
          await _save({});
        } catch (_) {
          _queue[0] = op;
          rethrow;
        }
      });

  Future<void> resolveRevision(
    RevisionConflict item,
    Map<String, bool> choices,
  ) async {
    if (!identical(review, item)) {
      throw const LibraryFailure('Confira a versão mais recente.');
    }
    await _replaceRevision(item.operation, item.resolve(choices), item.remote);
    _review = null;
    await sync();
  }

  bool _rejectedMove = false;
  bool get canCancelMove =>
      _review == null && _rejectedMove && pending > 0 && !syncing;
  Future<void> cancelRejectedMove() async {
    if (!canCancelMove) return;
    await _locked(() async {
      if (!canCancelMove) return;
      final op = _queue.removeAt(0);
      try {
        await _save({});
      } catch (_) {
        _queue.insert(0, op);
        rethrow;
      }
      conflict = null;
      _rejectedMove = false;
    });
    await sync();
  }

  bool _closed = false, syncing = false, offline = false;
  String? conflict;
  int get pending => _queue.length;
  String? collector;
  String device = const Uuid().v4();
  String get annotations {
    final data = jsonDecode(collector ?? '{}') as _Row;
    for (final row in _copies.values) {
      final id = "${row['registrationId']}:${row['ordinal']}";
      if ((row['copyVersion'] ?? 0) > 0) {
        data['tag:$id'] = row['tag'] ?? '';
        data['position:$id'] = row['position'] ?? '';
      }
    }
    return jsonEncode(data);
  }

  Future<void> revise(
    String logicalId, {
    bool? archived,
    String? tag,
    String? position,
    int? expected,
  }) async {
    final row = _copies.values
        .where((r) => "${r['registrationId']}:${r['ordinal']}" == logicalId)
        .firstOrNull;
    if (row == null) throw const LibraryFailure('Atualize o exemplar.');
    final version = row['copyVersion'] ?? 0;
    if (expected != null && version != expected) {
      throw const LibraryFailure('O exemplar mudou. Abra o painel novamente.');
    }
    await request(
      '$root/${row['collection']}/copies/${row['id']}/revisions/${const Uuid().v4()}',
      body: {
        'version': version,
        'archived': archived ?? row['archived'] ?? false,
        'device': device,
        'tag': tag ?? row['tag'] ?? '',
        'position': position ?? row['position'] ?? '',
      },
    );
  }

  List<Map<String, dynamic>> get trash => [
    for (final row in _copies.values)
      if (row['archived'] == true) row,
  ];
  Future<void> archive(String id, bool archived) async {
    final row = _copies[id];
    if (row == null) throw const LibraryFailure('Atualize o exemplar.');
    await revise(
      "${row['registrationId']}:${row['ordinal']}",
      archived: archived,
    );
  }

  Future<void> saveCollector(String data) => _locked(() async {
    if (_closed) throw StateError('Acervo fechado');
    final before = collector;
    collector = data;
    try {
      await _save({'collector': data});
    } catch (_) {
      collector = before;
      rethrow;
    }
  });
  int revision = 0;
  DateTime? get lastRefresh => _lastRefresh;
  List<String> get actions => [for (final op in _queue) _action(op['path'])];
  String _action(String path) {
    if (path.contains('contributions')) return 'Criar edição';
    if (path.contains('registrations')) return 'Cadastrar exemplares';
    if (path.contains('/revisions/')) return 'Atualizar exemplar';
    if (path.contains('inventory')) return 'Atualizar histórico';
    if (path.contains('shelves')) return 'Salvar estante';
    if (path.split('/').length == 3) return 'Criar acervo';
    return 'Mover exemplares';
  }

  Future<List<Map<String, dynamic>>> backupBooks() async {
    final snapshot = await _vault?.read(backup: true);
    return List<Map<String, dynamic>>.from(snapshot?['copies'] ?? [])
        .where((row) => row['archived'] != true)
        .toList();
  }

  List<Map<String, dynamic>> get books => [
    for (final c in _copies.values)
      if (c['archived'] != true)
        {...c, 'library': _collections[c['collection']]?['name']},
  ];
  final _pages = CopyPages();
  int _generation = 0;
  List<_Row>? _ordered;
  Map<String, int>? _buckets;
  Future<void>? _indexing;
  void _invalidatePages() {
    browse.invalidate();
    _generation++;
    _ordered = null;
    _buckets = null;
    _pages.clear();
  }

  Future<void> _buildIndex(LibraryVault vault, int generation) async {
    final ordered = _copies.values.toList(growable: false);
    final buckets = <String, int>{};
    final ids = <int>[];
    final slice = Stopwatch()..start();
    for (final row in ordered) {
      ids.add(
        row['archived'] == true
            ? -1
            : buckets.putIfAbsent(row['collection'], () => buckets.length),
      );
      if (slice.elapsedMilliseconds >= 4) {
        await Future<void>.delayed(Duration.zero);
        if (generation != _generation || _closed) return;
        slice.reset();
      }
    }
    await vault.indexCopies(ids);
    if (generation == _generation && !_closed) {
      _ordered = ordered;
      _buckets = buckets;
    }
  }

  Future<List<_Row>> _copyPage(
    String collection,
    int offset,
    int limit, {
    String term = '',
    String? edition,
    String? category,
  }) async {
    final vault = _vault;
    if (vault != null &&
        _copies.length >= 2000 &&
        term.isEmpty &&
        edition == null &&
        category == null) {
      // Keep the first frame independent from SQLite index construction.
      if (_ordered == null && _indexing == null) {
        _indexing = _buildIndex(vault, _generation)
            .catchError((Object _) {
              debugPrint('Índice temporário indisponível.');
            })
            .whenComplete(() {
              _indexing = null;
            });
      }
      final ordered = _ordered;
      final bucket = _buckets?[collection];
      if (ordered != null && bucket != null) {
        final positions = await vault.copyOrdinals(bucket, offset, limit);
        if (identical(ordered, _ordered)) {
          return [for (final i in positions) ordered[i]];
        }
      }
    }
    return _pages.read(
      _copies.values,
      collection,
      offset,
      limit,
      term: term,
      edition: edition,
      category: category,
    );
  }

  int _failures = 0;
  int? retrySeconds;
  static const root = 'collection/acervos';
  Future<void> open() => _opening ??= _load();
  Future<void> _load() async {
    try {
      _vault =
          await (vaultFactory?.call() ??
              openNativeVault(owner, background: background));
      var state = await _vault?.read();
      if (background && state == null) return;
      if (state == null) {
        final box = await _storage;
        final raw = box.get('state') ?? '{}';
        state = raw.length > 250000
            ? await compute<String, Document>(_decode, raw)
            : _decode(raw);
        if (_vault != null && state.isNotEmpty) {
          try {
            await _vault!.write(state);
            final verified = await _vault!.read();
            if (verified == null ||
                !isEquivalentLibraryDocument(verified, state)) {
              throw const FormatException(
                'A cópia protegida não corresponde ao acervo legado.',
              );
            }
            await box.delete('state');
          } catch (_) {
            // Never leave a partial vault that could hide the preserved Hive
            // document on the next startup.
            await _vault!.clear();
            rethrow;
          }
        }
      }
      collector = state['collector'];
      device = state['device'] ?? device;
      for (final row in state['collections'] ?? []) {
        _collections[row['id']] = row;
      }
      for (final row in state['copies'] ?? []) {
        _remember(row);
      }
      for (final row in state['editions'] ?? []) {
        _editions[row['id']] = row;
      }
      for (final shelf in state['shelves'] ?? []) {
        _shelves[shelf['id']] = shelf;
      }
      for (final item in state['queue'] ?? []) {
        _queue.add(item);
      }
      if (_collections.isEmpty) {
        final id = const Uuid().v5(
          Namespace.url.value,
          'meu-acervo/default/$owner',
        );
        _collections[id] = {'id': id, 'name': 'Meu Acervo'};
        if (state.isEmpty) {
          _queue.add({
            'path': '$root/$id',
            'body': {'name': 'Meu Acervo'},
          });
          await _save();
        }
      }
      if (!background && pending > 0) unawaited(schedule?.call(owner));
      _schedule(0);
    } catch (_) {
      final vault = _vault;
      _vault = null;
      await vault?.close();
      _opening = null;
      _queue.clear();
      _invalidatePages();
      _copies.clear();
      _editions.clear();
      _collections.clear();
      _shelves.clear();
      throw const LibraryFailure(
        'Não foi possível abrir o acervo salvo. Os dados foram preservados.',
      );
    }
  }

  void _remember(_Row row) {
    _copies[row['id']] = row;
    final e = row['edition'] as _Row;
    _editions[e['id']] = e;
  }

  Future<void> _save([Document? patch, Document? snapshot]) async {
    _invalidatePages();
    try {
      if (patch != null && _vault != null) {
        await _vault!.patch({...patch, 'queue': _queue, 'device': device});
        return;
      }
      final state =
          snapshot ??
          <String, dynamic>{
            'collections': _collections.values.toList(),
            'copies': _copies.values.toList(),
            'editions': _editions.values.toList(),
            'queue': _queue,
            'collector': collector,
            'device': device,
            'shelves': _shelves.values.toList(),
          };
      if (_vault != null) {
        await _vault!.write(state);
        return;
      }
      final encoded = _copies.length + _editions.length > 500
          ? await compute(_encode, state)
          : _encode(state);
      await (await _storage).put('state', encoded);
    } catch (_) {
      throw const LibraryFailure(
        'Falha ao gravar no dispositivo. Confira o espaço disponível.',
      );
    }
  }

  Future<void> _locked(Future<void> Function() action) {
    final next = _serial.then((_) => action());
    _serial = next.catchError((Object _) {});
    return next;
  }

  void _signal() {
    if (!_closed) notifyListeners();
  }

  void _schedule(int seconds) {
    if (_paused) return;
    if (background) return;
    if (_closed) return;
    _timer?.cancel();
    _timer = Timer(Duration(seconds: seconds), sync);
  }

  Future<void> shutdown() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    try {
      await _opening;
    } catch (_) {}
    await _serial;
    await _indexing;
    await _vault?.close();
  }

  @override
  void dispose() {
    unawaited(shutdown());
    super.dispose();
  }

  String _resolve(String id) {
    if (!id.startsWith('local-')) return id;
    return _copies[id]?['serverId'] as String? ??
        (throw const LibraryFailure(
          'Exemplar pendente de confirmação.',
          statusCode: 409,
        ));
  }

  CopyDownload? _download;
  int downloaded = 0;
  String? syncError;
  bool _checkpointPending = false;

  Future<void> sync() async {
    if (_closed || syncing) return;
    syncing = true;
    _review = null;
    downloaded = 0;
    retrySeconds = null;
    syncError = null;
    _rejectedMove = false;
    conflict = null;
    _timer?.cancel();
    _signal();
    try {
      await open();
      if (_checkpointPending) {
        await _vault?.checkpoint();
        _checkpointPending = false;
      }
      final elapsed = Stopwatch()..start();
      final rebased = <String>{};
      while (!_closed && _queue.isNotEmpty) {
        if (background && elapsed.elapsedMilliseconds > 2500) return;
        final op = _queue.first;
        final path = op['path'] as String;
        final body = op['body'] as _Row;
        final parts = path.split('/');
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
              if (body['ids'] != null)
                'ids': [for (final id in body['ids']) _resolve(id)],
            },
          );
        } on LibraryFailure catch (failure) {
          final current = failure.current;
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
          await _replaceRevision(op, merged, current);
          continue;
        }
        if (_closed) return;
        await _locked(() async {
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
            await _save(patch);
            if (previous.isNotEmpty) revision++;
          } catch (_) {
            _invalidatePages();
            _copies.addAll(previous);
            _queue.insert(0, op);
            rethrow;
          }
        });
      }
      if (_closed) return;
      if (background) return;
      if (!_closed && pending == 0) unawaited(cancel?.call(owner));
      Future<List> manifest() async =>
          await remote.request(root, query: {'revisions': '1'}) as List;
      final list = await manifest();
      final unchanged = {
        for (final a in list)
          if (a['revision'] != null &&
              a['revision'] == _collections[a['id']]?['revision'])
            a['id'],
      };
      if (unchanged.length == list.length &&
          list.length == _collections.length) {
        _lastRefresh = DateTime.now();
        _failures = 0;
        offline = false;
        return;
      }
      final fresh = <String, _Row>{};
      final shelves = <String, _Row>{};
      for (final c in _copies.values) {
        if (unchanged.contains(c['collection'])) fresh[c['id']] = c;
      }
      for (final s in _shelves.values) {
        if (unchanged.contains(s['collection'])) shelves[s['id']] = s;
      }
      for (final a in list) {
        if (unchanged.contains(a['id'])) continue;
        final base = '$root/${a['id']}';
        for (final item in await remote.request('$base/shelves') as List) {
          shelves[item['id']] = {...item as _Row, 'collection': a['id']};
        }
        if (a['syncPageSize'] == 500 && a['revision'] is String) {
          if (_download?.revision != a['revision'] ||
              _download?.collection != a['id']) {
            _download = CopyDownload(a['id'], a['revision']);
          }
          final download = _download!;
          final start = downloaded;
          if (!await download.fetch(
            remote,
            _copies,
            () => _closed || pending > 0,
            (count) {
              downloaded = start + count;
              _signal();
            },
            restore: (seq) async => _vault?.stagedPage(download.scope, seq),
            save: (seq, page) => _locked(() async {
              if (!_closed && pending == 0 && identical(download, _download)) {
                await _vault?.stagePage(download.scope, seq, page);
              }
            }),
          )) {
            return;
          }
          fresh.addAll(download.rows);
          _download = null;
          continue;
        }
        int? offset = 0;
        while (offset != null) {
          if (_closed || _queue.isNotEmpty) return;
          final page = await remote.request(
            '$root/${a['id']}/copies',
            query: {'offset': '$offset', 'includeArchived': '1'},
          ) as _Row;
          for (final row in page['items']) {
            fresh[row['id']] = {
              ...row as _Row,
              'collection': a['id'],
              'events': _copies[row['id']]?['events'],
            };
          }
          final next = page['nextOffset'] as int?;
          if (next != null && next <= offset) throw const FormatException();
          offset = next;
        }
        for (int start = 0; ; start += 200) {
          if (_closed || _queue.isNotEmpty) return;
          final items = await remote.request(
            '$base/inventory',
            query: {'offset': '$start'},
          ) as List;
          for (final item in items) {
            fresh[item['id']]?['inventory'] = item;
          }
          if (items.length < 200) break;
        }
      }
      if (list.any((a) => a['revision'] != null) &&
          unchanged.length != list.length &&
          jsonEncode(list) != jsonEncode(await manifest())) {
        throw const LibraryFailure('Acervo mudou durante a sincronização.');
      }
      await _locked(() async {
        if (unchanged.length == list.length &&
            list.length == _collections.length) {
          return;
        }
        if (_closed || _queue.isNotEmpty || list.isEmpty) return;
        final collections = {
          for (final a in list) a['id'] as String: a as _Row,
        };
        final editions = {..._editions};
        for (final row in fresh.values) {
          final edition = row['edition'] as _Row;
          editions[edition['id']] = edition;
        }
        await _save(null, {
          'collections': collections.values.toList(),
          'copies': fresh.values.toList(),
          'editions': editions.values.toList(),
          'shelves': shelves.values.toList(),
          'queue': _queue,
          'collector': collector,
          'device': device,
        });
        _invalidatePages();
        _collections = collections;
        _copies = fresh;
        _shelves = shelves;
        _editions = editions;
        _checkpointPending = true;
        await _vault?.checkpoint();
        _checkpointPending = false;
        revision++;
      });
      _lastRefresh = DateTime.now();
      _failures = 0;
      offline = false;
      conflict = null;
    } on LibraryFailure catch (e) {
      syncError = e.message;
      if ([400, 401, 403, 404, 409].contains(e.statusCode) ||
          e.kind == LibraryFailureKind.auth) {
        conflict = e.message;
        if (pending > 0 && [404, 409].contains(e.statusCode)) {
          final path = _queue.first['path'] as String;
          _rejectedMove =
              path.contains('/revisions/') ||
              path.endsWith('/location') ||
              path.endsWith('/batch') ||
              path.contains('/destination/');
        }
      }
      offline = true;
    } catch (_) {
      syncError = 'Falha ao atualizar os dados. Tente sincronizar novamente.';
      offline = true;
    } finally {
      syncing = false;
      _signal();
      if (conflict == null) {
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

  @override
  Future<Object?> request(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool text = false,
    bool bytes = false,
    bool acceptMissing = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    await open();
    final parts = path.split('/');
    if (_closed) throw const LibraryFailure('Conta desconectada.');
    if (path.startsWith('loans/')) {
      if (offline || pending > 0) {
        throw const LibraryFailure('Sincronize o acervo antes de emprestar.');
      }
      return remote.request(path, body: body);
    }
    if (parts.last == 'location' && body == null) {
      final c = _copies[parts[4]];
      if (c == null || c['collection'] != parts[2]) {
        throw const LibraryFailure('Atualize o exemplar.');
      }
      if (!offline && pending == 0 && !parts[4].startsWith('local-')) {
        try {
          return await remote.request(
            path,
            timeout: const Duration(seconds: 4),
          );
        } on LibraryFailure catch (e) {
          if (e.statusCode != null && e.statusCode! < 500) rethrow;
        }
      }
      return {'shelf': _shelves[c['shelfId']], 'loaned': c['loaned'] == true};
    }
    if (body != null) {
      _Row? result;
      await _locked(() async {
        _download = null;
        final queueLength = _queue.length;
        final registrationShelf =
            parts.length == 5 && parts[3] == 'registrations'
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
            for (int i = 1; i <= body['quantity']; i++)
              'local-${parts.last}-$i',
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
        } else if (path.startsWith('$root/') && parts.length == 3) {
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
            throw const LibraryFailure(
              'Confira a localização ou o empréstimo.',
            );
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
            throw const LibraryFailure(
              'Devolva o exemplar antes de removê-lo.',
            );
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
                for (final id in body['ids'])
                  beforeCopies[id]?['shelfId'] ?? '-',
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
              'path': '$root/${parts[2]}/batch',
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
        } catch (_) {
          _invalidatePages();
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
    if (path == root) return _collections.values.toList();
    if (parts.last == 'shelves') {
      return _shelves.values.where((s) => s['collection'] == parts[2]).toList();
    }
    if (parts.last == 'inventory') {
      _Row inventory(_Row c) => {
        ...?c['inventory'] as _Row?,
        'id': c['id'],
        'title': c['edition']['title'],
        'author': c['edition']['author'],
        'location': c['shelf'],
        'condition': c['inventory']?['condition'] ?? '',
        'events': c['events'] ?? [],
      };
      if (parts.length == 4) {
        return (await _copyPage(
          parts[2],
          int.parse(query?['offset'] ?? '0'),
          200,
        )).map(inventory).toList();
      }
      final c = _copies[parts[4]];
      if (c == null) throw const LibraryFailure('Atualize o exemplar.');
      if (!offline && pending == 0 && !parts[4].startsWith('local-')) {
        try {
          final data = await remote.request(path) as _Row;
          await _locked(() async {
            if (_copies[parts[4]] == c) {
              c['events'] = data['events'];
              c['inventory'] = data;
              await _save({'copies:${parts[4]}': c});
            }
          });
          return data;
        } on LibraryFailure catch (e) {
          if (e.statusCode != null && e.statusCode! < 500) rethrow;
        }
      }
      return inventory(c);
    }
    final catalog = path == 'catalog/editions';
    if (catalog &&
        !offline &&
        !_queue.any((o) => o['path'].startsWith('catalog/'))) {
      try {
        final page = await remote.request(
          path,
          query: query,
          timeout: const Duration(seconds: 4),
        ) as _Row;
        for (final e in page['items']) {
          _editions[e['id']] = e;
        }
        if (!_queue.any((o) => o['path'].startsWith('catalog/'))) return page;
      } on LibraryFailure catch (e) {
        if ([400, 404].contains(e.statusCode)) rethrow;
        offline = true;
        _schedule(4);
        _signal();
      }
    }
    final q = query?['q']?.toLowerCase() ?? '';
    final offset = int.parse(query?['offset'] ?? '0');
    final edition = query?['editionId'], category = query?['category'];
    final rows = catalog
        ? _editions.values
              .where(
                (e) =>
                    (edition == null || e['id'] == edition) &&
                    (category == null || e['category'] == category) &&
                    (q.isEmpty || CopyPages.matchesText(e, e['shelf'], q)),
              )
              .skip(offset)
              .take(51)
              .toList()
        : browseByTitle && edition == null
        ? await browse.read(
            _copies.values,
            parts[2],
            offset,
            51,
            term: q,
            category: category,
          )
        : await _copyPage(
            parts[2],
            offset,
            51,
            term: q,
            edition: edition,
            category: category,
          );
    return {
      'items': rows.take(50).toList(),
      'nextOffset': rows.length > 50 ? offset + 50 : null,
    };
  }
}
