import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show listEquals;

import 'cover_sources.dart';
import 'cover_validation.dart';
import 'isbn.dart';

typedef CoverOption = ({Uint8List bytes, String source});
typedef CoverRead = Future<Uint8List?> Function();

class BookCoverResolver {
  BookCoverResolver(http.Client client) : _sources = CoverSources(client);
  static final shared = BookCoverResolver(http.Client());
  final CoverSources _sources;
  final _pending = <String, Future<Uint8List?>>{};
  final _waiting = Queue<Completer<void>>();
  int _active = 0;

  Future<Uint8List?> privateCover(CoverRead read) => _limited(read);

  Future<T> _limited<T>(Future<T> Function() action) async {
    if (_active >= 3) {
      final gate = Completer<void>();
      _waiting.add(gate);
      await gate.future;
    } else {
      _active++;
    }
    try {
      return await action();
    } finally {
      if (_waiting.isEmpty) {
        _active--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  // Only validated public images go here. Private editions stay in their vault.
  Future<LazyBox<Uint8List>> _disk() =>
      Hive.openLazyBox<Uint8List>('public_isbn_covers_v1');
  Future<Uint8List?> _cached(String code) async {
    try {
      final box = await _disk();
      final bytes = await box.get(code);
      if (bytes != null) {
        if (await validCover(bytes)) return bytes;
        await box.delete(code);
      }
    } catch (_) {
      /* optional cache */
    }
    return null;
  }

  Future<Uint8List?> resolve(
    String raw, {
    CoverRead? custom,
    CoverRead? catalog,
  }) async {
    final chosen = await custom?.call();
    if (chosen != null) return chosen;
    final code = isbn13(raw);
    if (code == null) return catalog?.call();
    if (catalog != null) {
      final cached = await _cached(code);
      if (cached != null) return cached;
      final local = await _limited(catalog);
      if (local != null) return local;
    }
    return _pending[code] ??=
        _limited(() async {
          if (catalog == null) {
            final cached = await _cached(code);
            if (cached != null) return cached;
          }
          for (final source in CoverSource.values) {
            final bytes = await _sources.fetch(source, code);
            if (bytes == null) continue;
            try {
              await (await _disk()).put(code, bytes);
            } catch (_) {
              /* full or unavailable */
            }
            return bytes;
          }
          return null;
        }).whenComplete(() {
          _pending.remove(code);
        });
  }

  Future<List<CoverOption>> options(String raw) async {
    final code = isbn13(raw);
    if (code == null) return [];
    return _limited(() async {
      final result = <CoverOption>[];
      for (final source in CoverSource.values) {
        final bytes = await _sources.fetch(source, code);
        if (bytes != null &&
            !result.any((item) => listEquals(item.bytes, bytes))) {
          result.add((bytes: bytes, source: source.label));
        }
      }
      return result;
    });
  }
}
