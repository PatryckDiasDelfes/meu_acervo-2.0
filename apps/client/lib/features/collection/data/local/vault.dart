import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;

typedef Document = Map<String, dynamic>;

final _recordDecoder = utf8.decoder.fuse(json.decoder);

typedef _EncryptedRecord = (String, Uint8List);
typedef _DecodedRecord = (String, Object?, String?);

Future<List<_DecodedRecord>> _decodeRecords(
  (List<int>, List<_EncryptedRecord>, bool) work,
) async {
  final (keyBytes, records, sign) = work;
  final cipher = AesGcm.with256bits();
  final key = SecretKey(keyBytes);
  try {
    final output = <_DecodedRecord>[];
    for (final (id, payload) in records) {
      output.add(await _decodeRecord(id, payload, key, cipher, sign));
    }
    return output;
  } finally {
    key.destroy();
  }
}

Future<_DecodedRecord> _decodeRecord(
  String id,
  Uint8List payload,
  SecretKey key,
  AesGcm cipher,
  bool sign,
) async {
  final box = SecretBox.fromConcatenation(
    payload,
    nonceLength: 12,
    macLength: 16,
    copy: false,
  );
  final bytes = await cipher.decrypt(box, secretKey: key, aad: utf8.encode(id));
  return (
    id,
    _recordDecoder.convert(bytes),
    sign ? sha256.convert(bytes).toString() : null,
  );
}

class LibraryVault extends GeneratedDatabase {
  LibraryVault(super.executor, this.key, {this.release});
  final void Function()? release;
  @override
  Future<void> close() async {
    try {
      await super.close();
    } finally {
      release?.call();
    }
  }

  final SecretKey key;
  final cipher = AesGcm.with256bits();
  final _previous = <String, String>{};
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo> get allTables => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await customStatement(
        'CREATE TABLE records (id TEXT PRIMARY KEY, payload BLOB NOT NULL)',
      );
      await customStatement(
        'CREATE TABLE recovery (id TEXT PRIMARY KEY, payload BLOB NOT NULL)',
      );
    },
  );
  // Temporary data belongs to this account's vault and is never backed up.
  Future<void> _prepareDownloads() => customStatement(
    'CREATE TABLE IF NOT EXISTS download_pages (library TEXT NOT NULL, seq INTEGER NOT NULL, payload BLOB NOT NULL, PRIMARY KEY(library,seq))',
  );

  Future<void> stagePage(
    ({String collection, String revision}) scope,
    int seq,
    Document page,
  ) async {
    final encrypted = await _seal(
      'download:${scope.collection}:${scope.revision}:$seq',
      utf8.encode(jsonEncode(page)),
    );
    await _prepareDownloads();
    await transaction(() async {
      final library = _signature(scope.collection);
      if (seq == 0) {
        await customStatement('DELETE FROM download_pages WHERE library=?', [
          library,
        ]);
      }
      await customStatement(
        'INSERT OR REPLACE INTO download_pages VALUES (?,?,?)',
        [library, seq, encrypted],
      );
    });
  }

  Future<Document?> stagedPage(
    ({String collection, String revision}) scope,
    int seq,
  ) async {
    if (seq == 0) await _prepareDownloads();
    final row = await customSelect(
      'SELECT payload FROM download_pages WHERE library=? AND seq=?',
      variables: [
        Variable.withString(_signature(scope.collection)),
        Variable.withInt(seq),
      ],
    ).getSingleOrNull();
    if (row == null) return null;
    try {
      final box = SecretBox.fromConcatenation(
        row.read<Uint8List>('payload'),
        nonceLength: 12,
        macLength: 16,
      );
      final data = await cipher.decrypt(
        box,
        secretKey: key,
        aad: utf8.encode('download:${scope.collection}:${scope.revision}:$seq'),
      );
      return jsonDecode(utf8.decode(data)) as Document;
    } on SecretBoxAuthenticationError {
      // Temporary pages from a different revision must be fetched again.
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _ensureCovers() => customStatement(
    'CREATE TABLE IF NOT EXISTS covers (id TEXT PRIMARY KEY, payload BLOB NOT NULL, saved INTEGER NOT NULL)',
  );

  Future<void> storeCover(String id, Uint8List? bytes) async {
    await _ensureCovers();
    if (bytes == null || bytes.isEmpty || bytes.length > 256 * 1024) {
      await customStatement('DELETE FROM covers WHERE id = ?', [id]);
      return;
    }
    final box = await cipher.encrypt(
      bytes,
      secretKey: key,
      aad: utf8.encode('cover:$id'),
    );
    await transaction(() async {
      await customStatement('INSERT OR REPLACE INTO covers VALUES (?,?,?)', [
        id,
        box.concatenation(),
        DateTime.now().millisecondsSinceEpoch,
      ]);
      // Adapt to thumbnail size while keeping an 8 MiB encrypted payload budget.
      await customStatement(
        '''
        DELETE FROM covers WHERE rowid IN (
          SELECT rid FROM (
            SELECT rowid AS rid, saved,
              sum(length(payload)) OVER (ORDER BY saved DESC,rowid DESC) AS bytes,
              row_number() OVER (ORDER BY saved DESC,rowid DESC) AS rank
            FROM covers
          ) WHERE bytes>8388608 OR rank>256 OR saved<?
        )
      ''',
        [
          DateTime.now()
              .subtract(const Duration(days: 7))
              .millisecondsSinceEpoch,
        ],
      );
    });
  }

  Future<Uint8List?> readCover(String id) async {
    await _ensureCovers();
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;
    final row = await customSelect(
      'SELECT payload FROM covers WHERE id = ? AND saved >= ?',
      variables: [Variable.withString(id), Variable.withInt(cutoff)],
    ).getSingleOrNull();
    if (row == null) return null;
    final box = SecretBox.fromConcatenation(
      row.read<Uint8List>('payload'),
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await cipher.decrypt(box, secretKey: key, aad: utf8.encode('cover:$id')),
    );
  }

  static const groups = ['collections', 'copies', 'editions', 'shelves'];
  Future<Uint8List> _seal(String id, List<int> value) async {
    final box = await cipher.encrypt(
      value,
      secretKey: key,
      aad: utf8.encode(id),
    );
    return box.concatenation();
  }

  // Connection-local index. Only ordinal positions are sent to SQLite.
  Future<void> indexCopies(List<int> buckets) async {
    await transaction(() async {
      await customStatement(
        'CREATE TEMP TABLE IF NOT EXISTS copy_order (bucket INTEGER, pos INTEGER, ordinal INTEGER, PRIMARY KEY(bucket,pos)) WITHOUT ROWID',
      );
      await customStatement('DELETE FROM copy_order');
      await customStatement(
        'INSERT INTO copy_order SELECT value, row_number() OVER (PARTITION BY value ORDER BY key)-1, key FROM json_each(?) WHERE value>=0',
        [jsonEncode(buckets)],
      );
    });
  }

  Future<List<int>> copyOrdinals(int bucket, int offset, int limit) async {
    final rows = await customSelect(
      'SELECT ordinal FROM copy_order WHERE bucket=? AND pos>=? ORDER BY pos LIMIT ?',
      variables: [
        Variable.withInt(bucket),
        Variable.withInt(offset),
        Variable.withInt(limit),
      ],
    ).get();
    return rows.map((r) => r.read<int>('ordinal')).toList(growable: false);
  }

  Future<bool> hasPendingOperations() async {
    const id = 'queue';
    final row = await customSelect(
      'SELECT payload FROM records WHERE id = ?',
      variables: [Variable.withString(id)],
    ).getSingleOrNull();
    if (row == null) return false;
    final box = SecretBox.fromConcatenation(
      row.read<Uint8List>('payload'),
      nonceLength: 12,
      macLength: 16,
      copy: false,
    );
    final data = _recordDecoder.convert(
      await cipher.decrypt(box, secretKey: key, aad: utf8.encode(id)),
    );
    if (data is! List) throw const FormatException('Fila local inválida');
    return data.isNotEmpty;
  }

  Future<Document?> read({bool backup = false}) async {
    return transaction(() async {
      final table = backup ? 'recovery' : 'records';
      String cursor = '';
      final state = <String, dynamic>{for (final g in groups) g: <Document>[]};
      final previous = <String, String>{};
      final slice = Stopwatch()..start();
      void add(_DecodedRecord row) {
        final (id, value, signature) = row;
        cursor = id;
        if (signature != null) previous[id] = signature;
        if (id == 'queue' || id == 'collector' || id == 'device') {
          state[id] = value;
        } else {
          state[id.split(':').first].add(value);
        }
      }

      List<int>? keyBytes;
      while (true) {
        final rows = await customSelect(
          'SELECT id, payload FROM $table WHERE id > ? ORDER BY id LIMIT 2048',
          variables: [Variable.withString(cursor)],
        ).get();
        if (rows.isEmpty) break;
        if (!kIsWeb && rows.length >= 1024) {
          // Decode bounded batches off the UI isolate. Keep SQL ordering and
          // merge results only after both halves authenticate successfully.
          final records = [
            for (final row in rows)
              (row.read<String>('id'), row.read<Uint8List>('payload')),
          ];
          final secret = keyBytes ??= await key.extractBytes();
          final mid = records.length ~/ 2;
          final batches = await Future.wait([
            compute(_decodeRecords, (secret, records.sublist(0, mid), !backup)),
            compute(_decodeRecords, (secret, records.sublist(mid), !backup)),
          ]);
          for (final batch in batches) {
            for (final row in batch) {
              add(row);
            }
          }
          continue;
        }
        for (final row in rows) {
          if (slice.elapsedMilliseconds >= 5) {
            await Future<void>.delayed(Duration.zero);
            slice.reset();
          }
          add(
            await _decodeRecord(
              row.read<String>('id'),
              row.read<Uint8List>('payload'),
              key,
              cipher,
              !backup,
            ),
          );
        }
      }
      if (cursor.isEmpty) return null;
      if (state['queue'] is! List) {
        throw const FormatException('Acervo incompleto');
      }
      if (!backup) {
        _previous
          ..clear()
          ..addAll(previous);
      }
      return state;
    });
  }

  String _signature(String value) =>
      sha256.convert(utf8.encode(value)).toString();

  Future<void> write(Document state) async {
    // Encode one record at a time, keeping only signatures and encrypted changes.
    Iterable<MapEntry<String, dynamic>> records() sync* {
      for (final key in ['queue', 'device', 'collector']) {
        if (key == 'queue' || state[key] != null) {
          yield MapEntry(key, state[key]);
        }
      }
      for (final group in groups) {
        for (final item in state[group]) {
          yield MapEntry('$group:${item['id']}', item);
        }
      }
    }

    await _commit(records(), replace: true);
  }

  // Queue acknowledgement and dependent copy IDs must be durable together.
  Future<void> patch(Document changes) async {
    if (_previous.isEmpty) {
      throw StateError('Carregue o acervo antes de atualizar.');
    }
    await _commit(changes.entries, replace: false);
  }

  Future<void> _commit(
    Iterable<MapEntry<String, dynamic>> next, {
    required bool replace,
  }) async {
    final updates = <String, Uint8List>{};
    final signatures = <String, String>{};
    final slice = Stopwatch()..start();
    for (final e in next) {
      if (slice.elapsedMilliseconds >= 5) {
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
      final bytes = utf8.encode(jsonEncode(e.value));
      final signature = sha256.convert(bytes).toString();
      signatures[e.key] = signature;
      if (_previous[e.key] != signature) {
        updates[e.key] = await _seal(e.key, bytes);
      }
    }
    final removed = !replace
        ? <String>[]
        : _previous.keys.where((id) => !signatures.containsKey(id)).toList();
    if (updates.isEmpty && removed.isEmpty) return;
    await transaction(() async {
      await customStatement('DROP TABLE IF EXISTS downloads');
      await batch((b) {
        for (final id in removed) {
          b.customStatement('DELETE FROM records WHERE id=?', [id]);
        }
        updates.forEach(
          (id, data) => b.customStatement(
            'INSERT OR REPLACE INTO records VALUES (?,?)',
            [id, data],
          ),
        );
      });
      if (await customSelect('SELECT 1 FROM recovery LIMIT 1')
              .getSingleOrNull() ==
          null) {
        await customStatement('INSERT INTO recovery SELECT * FROM records');
      }
    });
    if (replace) _previous.clear();
    _previous.addAll(signatures);
  }

  /// Removes an incomplete migration so the preserved Hive document can
  /// be retried as the source of truth on the next open.
  Future<void> clear() async {
    await transaction(() async {
      await customStatement('DELETE FROM records');
      await customStatement('DELETE FROM recovery');
      await customStatement('DROP TABLE IF EXISTS covers');
      await customStatement('DROP TABLE IF EXISTS downloads');
      await customStatement('DROP TABLE IF EXISTS download_pages');
    });
    _previous.clear();
  }

  Future<void> checkpoint({
    bool discardDownloadPages = false,
    bool preserveRecovery = false,
  }) async {
    await transaction(() async {
      if (!preserveRecovery) {
        await customStatement('DELETE FROM recovery');
        await customStatement('INSERT INTO recovery SELECT * FROM records');
      }
      if (discardDownloadPages) {
        await customStatement('DROP TABLE IF EXISTS download_pages');
      }
    });
  }
}
