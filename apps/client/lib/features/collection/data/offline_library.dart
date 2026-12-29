import 'package:meu_acervo/shared/domain/library_search.dart';

import 'dart:developer' as developer;

import 'local/library_storage.dart';
import 'local/sync_history.dart';
import 'repositories/rest_library_repository.dart';
import '../domain/entities/acervo.dart';
import '../domain/entities/copy.dart';
export 'local/library_storage.dart' show isEquivalentLibraryDocument;
import 'local/offline_copy_index.dart';
import 'synchronization/library_pull.dart';
import 'local/copy_pages.dart' show CopyPages, LibraryBrowse;
import 'synchronization/revision_merge.dart';
import 'synchronization/copy_download.dart';
import 'synchronization/sync_diagnostic.dart';
import 'local/stub.dart' if (dart.library.io) 'local/native.dart';
import 'local/vault.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart'
    show SecretBoxAuthenticationError;
import 'package:flutter/foundation.dart';

import 'local/sqlite_error_stub.dart'
    if (dart.library.io) 'local/sqlite_error_native.dart';

import 'package:uuid/uuid.dart';

import '../../../core/errors/library_failure.dart';
import '../../../core/network/acervo_api.dart';
import '../domain/workspace_sync_store.dart';
import '../domain/workspace_lifecycle_store.dart';

part 'offline_commands.dart';
part 'offline_queries.dart';
part 'offline_sync.dart';

typedef _Row = Map<String, dynamic>;

enum _SyncStage { queue, remoteRefresh, localStorage }

// Only allow replay of explicitly supported operations with stable identities.
class OfflineLibrary extends ChangeNotifier
    implements AcervoApi, WorkspaceSyncStore, WorkspaceLifecycleStore {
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
  late final _index = OfflineCopyIndex(() => _copies, () => _vault);
  LibraryBrowse get browse => _index.browse;
  Iterable<String> shelfNames(String? id) =>
      _shelves.values
          .where((row) => row['collection'] == id)
          .map((row) => row['name'] as String)
          .toSet()
          .toList()
        ..sort();

  final Future<void> Function(String owner)? schedule;
  LibraryVault? _vault;

  Future<Uint8List?> readCover(String id) async {
    await open();
    return _vault?.readCover(id);
  }

  _Row? _pendingCover(String id) {
    final path = 'collection/copies/$id/cover';
    return _queue.reversed
        .where((item) => item['path'] == path || item['path'] == '$path/remove')
        .firstOrNull;
  }

  Future<Uint8List?> pendingCopyCover(String id) async {
    await open();
    final data = (_pendingCover(id)?['body'] as Map?)?['data'];
    return data is String ? compute(base64Decode, data) : null;
  }

  Future<bool> pendingCopyCoverRemoval(String id) async {
    await open();
    return (_pendingCover(id)?['path'] as String?)?.endsWith('/remove') == true;
  }

  Future<Object?> _copyCoverVersion(String id) async {
    final pending = _pendingCover(id);
    if (pending != null) {
      return {
        'version': (pending['body'] as Map)['expectedVersion'] ?? 'unknown',
      };
    }
    if (id.startsWith('local-') && _copies[id]?['serverId'] == null) {
      return {'version': 'none'};
    }
    final resolved = _resolve(id);
    final key = 'copy-version:$resolved';
    Object? response;
    try {
      response = await remote.request(
        'collection/copies/$resolved/cover/version',
      );
    } on LibraryFailure catch (error) {
      if (error.kind != LibraryFailureKind.network && error.statusCode != 503) {
        rethrow;
      }
      final cached = await readCover(key);
      return {'version': cached == null ? 'unknown' : utf8.decode(cached)};
    }
    if (response is Map && response['version'] is String) {
      await storeCover(
        key,
        Uint8List.fromList(utf8.encode(response['version'] as String)),
      );
    }
    return response;
  }

  ({_Row operation, String version})? _coverConflict;
  bool get hasCoverConflict => !syncing && _coverConflict != null;

  ({String copyId, String editionId})? get coverConflictTarget {
    final review = _coverConflict;
    if (review == null) return null;
    final id = (review.operation['path'] as String).split('/')[2];
    final editionId = _copies[id]?['edition']?['id'];
    return editionId is String ? (copyId: id, editionId: editionId) : null;
  }

  Future<void> resolveCoverConflict({required bool keepLocal}) async {
    final review = _coverConflict;
    if (!hasCoverConflict || review == null) return;
    await _locked(() async {
      if (_closed ||
          !hasCoverConflict ||
          !identical(_queue.firstOrNull, review.operation)) {
        return;
      }
      final old = _queue.removeAt(0);
      if (keepLocal) {
        _queue.insert(0, {
          ...old,
          'body': <String, dynamic>{
            ...old['body'] as _Row,
            'expectedVersion': review.version,
          },
        });
      }
      try {
        await _save({});
      } catch (_) {
        if (keepLocal) _queue.removeAt(0);
        _queue.insert(0, old);
        rethrow;
      }
      _coverConflict = null;
    });
    await sync();
  }

  Future<void> storeCover(String id, Uint8List? bytes) async {
    await _vault?.storeCover(id, bytes);
  }

  final AcervoApi remote;
  final String owner;
  late final _storage = LibraryStorage(owner);
  var _editions = <String, _Row>{};
  var _collections = <String, _Row>{};
  var _copies = <String, _Row>{};
  var _shelves = <String, _Row>{};
  final _queue = <_Row>[];
  Future<void>? _opening;
  Future<void> _serial = Future.value();
  Timer? _timer;
  DateTime? _lastRefresh;
  DateTime? _lastSyncedAt;
  DateTime? _lastAttemptAt;
  SyncFailureDetails? _syncFailure;
  SyncOperation? _activeSyncOperation;
  _SyncStage _syncStage = _SyncStage.queue;
  late final _syncHistory = SyncHistory(owner);

  Future<void> _restoreSyncHistory() async {
    final saved = await _syncHistory.read();
    final attempted = await _syncHistory.readAttempt();
    if (_closed) return;
    _lastSyncedAt ??= saved;
    _lastAttemptAt ??= attempted;
    _signal();
  }

  Future<void> _recordSyncAttempt() async {
    final now = DateTime.now();
    _lastAttemptAt = now;
    await _syncHistory.writeAttempt(now);
  }

  Future<void> _recordSuccessfulSync() async {
    final now = DateTime.now();
    _lastRefresh = now;
    _lastSyncedAt = now;
    await _syncHistory.write(now);
  }

  SyncDiagnostic get syncDiagnostic => SyncDiagnostic(
    lastAttemptAt: _lastAttemptAt,
    lastCompletedAt: lastSyncedAt,
    pending: pending,
    failure: _syncFailure,
  );

  String? get syncBlockedOperation => _syncFailure?.operation.label;
  String? get syncBlockedReason => _syncFailure?.reason;
  SyncFailureCategory? get syncFailureCategory => _syncFailure?.category;

  bool _paused = false;
  @override
  void pause() {
    _paused = true;
    if (syncing) _lastRefresh = null;
    _timer?.cancel();
  }

  @override
  void resume() {
    if (_closed) return;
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
  @override
  bool get canCancelMove =>
      _review == null && _rejectedMove && pending > 0 && !syncing;
  @override
  Future<void> cancelRejectedMove() async {
    if (!canCancelMove) return;
    final rejected = _queue.first;
    await _locked(() async {
      if (_closed || !canCancelMove || !identical(_queue.first, rejected)) {
        return;
      }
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
  @override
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

  Future<Map<String, String>> setCopyTags(
    String collection,
    Map<String, String> tags, {
    String? expected,
  }) async {
    await open();
    late Map<String, String> previous;
    await _locked(() async {
      previous = await _tagCopies(collection, tags, expected);
    });
    _signal();
    if (conflict == null) {
      unawaited(schedule?.call(owner));
      _schedule(1);
    }
    return previous;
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
  bool _openedEmpty = false;

  /// Returns a read-only remote page while the initial durable pull runs.
  Future<({Acervo collection, List<Copy> items})?> firstRemotePage() async {
    await open();
    if (!_canPreview) return null;
    final repository = RestLibraryRepository(remote);
    final collections = await repository.acervos();
    if (!_canPreview || collections.isEmpty) return null;
    final collection = collections.firstWhere(
      (candidate) => candidate.name == 'Meu Acervo',
      orElse: () => collections.first,
    );
    final page = await repository.copies(collection.id, null, 0);
    if (!_canPreview || page.items.isEmpty) return null;
    return (collection: collection, items: page.items);
  }

  bool get _canPreview =>
      _openedEmpty &&
      !background &&
      !_closed &&
      !_paused &&
      revision == 0 &&
      _copies.isEmpty;
  DateTime? get lastRefresh => _lastRefresh;
  DateTime? get lastAttemptAt => _lastAttemptAt;
  DateTime? get lastSyncedAt => _lastSyncedAt ?? lastRefresh;
  List<String> get actions => [for (final op in _queue) _action(op['path'])];
  String _action(String path) => SyncOperation.fromPath(path).label;

  Future<List<Map<String, dynamic>>> backupBooks() async {
    Document? snapshot;
    try {
      snapshot = await _vault?.read(backup: true);
    } catch (_) {
      // An unreadable recovery snapshot does not rule out the legacy copy.
    }
    snapshot ??= await _storage.legacyRecovery();
    return List<Map<String, dynamic>>.from(snapshot?['copies'] ?? [])
        .where((row) => row['archived'] != true)
        .toList();
  }

  List<Map<String, dynamic>> get books => [
    for (final c in _copies.values)
      if (c['archived'] != true)
        {...c, 'library': _collections[c['collection']]?['name']},
  ];
  int _failures = 0;
  int? retrySeconds;
  static const root = 'collection/acervos';
  Future<void> open() => _opening ??= _load();
  Future<void> _load() async {
    final trace = developer.TimelineTask()..start('library.restore');
    if (!background) unawaited(_restoreSyncHistory());
    try {
      _vault =
          await (vaultFactory?.call() ??
              openNativeVault(owner, background: background));
      final state = await _storage.load(_vault, background: background);
      if (state == null) return;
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
      _openedEmpty = state.isEmpty;
      if (_openedEmpty) {
        final id = const Uuid().v5(
          Namespace.url.value,
          'meu-acervo/default/$owner',
        );
        _collections[id] = {'id': id, 'name': 'Meu Acervo'};
        _queue.add({
          'path': '$root/$id',
          'body': {'name': 'Meu Acervo'},
        });
        await _save();
      }
      if (!_closed) {
        if (!background && pending > 0) unawaited(schedule?.call(owner));
        if (!syncing) _schedule(0);
      }
    } catch (error) {
      final vault = _vault;
      _vault = null;
      try {
        await vault?.close();
      } catch (_) {
        // Keep the original failure when releasing an unusable connection.
      }
      _opening = null;
      _queue.clear();
      _index.invalidate();
      _copies.clear();
      _editions.clear();
      _collections.clear();
      _shelves.clear();
      var hasLegacyCopy = false;
      if (!background) {
        try {
          hasLegacyCopy = await _storage.legacyRecovery() != null;
        } catch (_) {
          // Keep unreadable data on disk for recovery outside this session.
        }
      }
      final detail =
          sqliteOpenFailureMessage(error) ??
          switch (error) {
            SecretBoxAuthenticationError() =>
              'O cofre local não pôde ser descriptografado.',
            StateError(message: 'Chave ausente') =>
              'A chave do cofre local está indisponível.',
            FormatException() => 'O acervo salvo contém dados inválidos.',
            _ => 'Não foi possível abrir o acervo salvo.',
          };
      debugPrint('Falha ao abrir acervo local (${error.runtimeType}).');
      throw LibraryFailure(
        hasLegacyCopy
            ? '$detail Há uma cópia legada em Sincronização → Consultar cópia de recuperação.'
            : '$detail Os dados foram preservados.',
      );
    } finally {
      trace.finish();
    }
  }

  void _remember(_Row row) {
    _copies[row['id']] = row;
    final e = row['edition'] as _Row;
    _editions[e['id']] = e;
  }

  Future<void> _save([Document? patch, Document? snapshot]) async {
    _index.invalidate();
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
      await _storage.save(_vault, state);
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

  Future<void>? _closing;

  Future<void> shutdown() => _closing ??= _closeLocalStore();

  Future<void> _closeLocalStore() async {
    _closed = true;
    _timer?.cancel();
    try {
      await _opening;
    } catch (_) {}
    await _serial;
    await _index.close();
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

  Future<void>? _inFlight;
  @override
  Future<void> sync() {
    if (_closed || _paused) return Future.value();
    final current = _inFlight;
    if (current != null) return current;
    final completion = Completer<void>();
    _inFlight = completion.future;
    completion.complete(_synchronize().whenComplete(() => _inFlight = null));
    return completion.future;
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
    if (_closed) throw const LibraryFailure('Conta desconectada.');
    await open();
    final parts = path.split('/');
    if (_closed) throw const LibraryFailure('Conta desconectada.');
    if (path.startsWith('loans/')) {
      if (offline || pending > 0) {
        throw const LibraryFailure('Sincronize o acervo antes de emprestar.');
      }
      return remote.request(path, body: body);
    }

    if (parts.length >= 4 &&
        parts[0] == 'collection' &&
        parts[1] == 'copies' &&
        parts[3] == 'cover') {
      if (parts.length == 5 && parts.last == 'version' && body == null) {
        return _copyCoverVersion(parts[2]);
      }
      if (body != null &&
          (parts.length == 4 ||
              (parts.length == 5 && parts.last == 'remove'))) {
        return _queueCover(path, parts[2], body);
      }
    }

    final collection =
        path.startsWith('$root/') && parts.length >= 3 && !parts.contains('');
    final copy = collection && parts.length == 6 && parts[3] == 'copies';
    if (body != null) {
      final validCommand =
          collection &&
          switch (parts.length) {
            3 => true,
            4 => const {
              'batch',
              'batch-condition',
              'batch-series-metadata',
            }.contains(parts.last),
            5 => parts[3] == 'registrations' || parts[3] == 'shelves',
            6 =>
              (parts[3] == 'copies' && parts.last == 'location') ||
                  (parts[3] == 'shelves' &&
                      const {'name', 'remove'}.contains(parts.last)),
            7 =>
              parts[3] == 'copies' &&
                  const {
                    'inventory',
                    'destination',
                    'revisions',
                  }.contains(parts[5]),
            _ => false,
          };
      if (!validCommand &&
          !(path.startsWith('catalog/contributions/') &&
              parts.length == 3 &&
              parts.last.isNotEmpty)) {
        throw const LibraryFailure('Comando inválido.');
      }
      return _command(path, parts, body);
    }
    if (path != root &&
        path != 'catalog/editions' &&
        !(collection &&
            parts.length == 4 &&
            const {'copies', 'inventory', 'shelves'}.contains(parts.last)) &&
        !(copy && const {'location', 'inventory'}.contains(parts.last))) {
      throw const LibraryFailure('Consulta inválida.');
    }
    final result = await _query(path, parts, query);
    if (_closed) throw const LibraryFailure('Conta desconectada.');
    return result;
  }
}
