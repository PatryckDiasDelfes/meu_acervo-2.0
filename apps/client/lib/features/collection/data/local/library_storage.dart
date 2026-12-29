import 'package:meu_acervo/core/storage/app_hive.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import 'vault.dart';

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
_Row _decode(String data) {
  final state = jsonDecode(data) as _Row;
  // The first Hive snapshot format predates stored shelves.
  if (state.isNotEmpty) state.putIfAbsent('shelves', () => <_Row>[]);
  return state;
}

class LibraryStorage {
  LibraryStorage(this.owner);
  final String owner;
  String get _boxName => 'library_v1_$owner';
  late final Future<Box<String>> _storage = AppHive.openBox<String>(_boxName);

  Future<Document?> load(
    LibraryVault? vault, {
    required bool background,
  }) async {
    var state = await vault?.read();
    if (background && state == null) return null;
    if (state == null) {
      final box = await _storage;
      final raw = box.get('state') ?? '{}';
      state = raw.length > 250000
          ? await compute<String, Document>(_decode, raw)
          : _decode(raw);
      if (vault != null && state.isNotEmpty) {
        try {
          await vault.write(state);
          final verified = await vault.read();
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
          await vault.clear();
          rethrow;
        }
      }
    }

    return state;
  }

  /// Inspect the legacy copy without migrating it or switching the active
  /// source of truth. It may be older than the encrypted vault.
  Future<Document?> legacyRecovery() async {
    if (!await AppHive.boxExists(_boxName)) return null;
    final raw = (await _storage).get('state');
    if (raw == null) return null;
    final state = await compute<String, Document>(_decode, raw);
    for (final group in LibraryVault.groups) {
      final rows = state[group];
      if (rows is! List ||
          rows.any((row) => row is! Map || row['id'] is! String)) {
        throw const FormatException('Estrutura da cópia legada inválida.');
      }
    }
    if (state['queue'] is! List ||
        (state['queue'] as List).any(
          (row) => row is! Map || row['path'] is! String || row['body'] is! Map,
        ) ||
        (state['copies'] as List).any(
          (row) => row['edition'] is! Map || row['edition']['title'] is! String,
        )) {
      throw const FormatException('Conteúdo da cópia legada inválido.');
    }
    return state;
  }

  Future<void> save(LibraryVault? vault, Document state) async {
    if (vault != null) {
      await vault.write(state);
      return;
    }
    final encoded =
        (state['copies'] as List).length + (state['editions'] as List).length >
            500
        ? await compute(_encode, state)
        : _encode(state);
    await (await _storage).put('state', encoded);
  }
}
