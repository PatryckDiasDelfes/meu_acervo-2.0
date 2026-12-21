import 'package:meu_acervo/core/storage/app_hive.dart';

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
  final _metadataMisses = <String, DateTime>{};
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

  Future<LazyBox<Uint8List>> _disk() =>
      AppHive.openLazyBox<Uint8List>('public_isbn_covers_v1');

  Future<Uint8List?> _cached(String key) async {
    try {
      final box = await _disk();
      final bytes = await box.get(key);
      if (bytes != null) {
        if (await validCover(bytes)) return bytes;
        await box.delete(key);
      }
    } catch (_) {}
    return null;
  }

  String _metadataKey(String title, String author, String publisher) =>
      'meta:${title.trim().toLowerCase()}|${author.trim().toLowerCase()}|${publisher.trim().toLowerCase()}';

  Future<Uint8List?> _metadata({
    required String title,
    String author = '',
    String publisher = '',
  }) async {
    if (title.trim().length < 3) return null;
    final key = _metadataKey(title, author, publisher);
    final missUntil = _metadataMisses[key];
    if (missUntil != null) {
      if (missUntil.isAfter(DateTime.now())) return null;
      _metadataMisses.remove(key);
    }
    final cached = await _cached(key);
    if (cached != null) return cached;
    return _pending[key] ??=
        _limited(() async {
          final options = await _sources.byMetadata(
            title: title,
            author: author,
            publisher: publisher,
          );
          if (options.isEmpty) {
            _metadataMisses[key] = DateTime.now().add(
              const Duration(minutes: 30),
            );
            return null;
          }
          _metadataMisses.remove(key);
          final bytes = options.first.bytes;
          try {
            await (await _disk()).put(key, bytes);
          } catch (_) {}
          return bytes;
        }).whenComplete(() {
          _pending.remove(key);
        });
  }

  Future<Uint8List?> resolve(
    String raw, {
    CoverRead? custom,
    CoverRead? catalog,
    String title = '',
    String author = '',
    String publisher = '',
  }) async {
    final chosen = await custom?.call();
    if (chosen != null) return chosen;
    final code = isbn13(raw);
    if (code == null) {
      final local = catalog == null ? null : await _limited(catalog);
      if (local != null) return local;
      return _metadata(title: title, author: author, publisher: publisher);
    }
    if (catalog != null) {
      final cached = await _cached(code);
      if (cached != null) return cached;
      final local = await _limited(catalog);
      if (local != null) return local;
    }
    final found = await (_pending[code] ??=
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
            } catch (_) {}
            return bytes;
          }
          return null;
        }).whenComplete(() {
          _pending.remove(code);
        }));
    if (found != null) return found;
    return _metadata(title: title, author: author, publisher: publisher);
  }

  Future<List<CoverOption>> options(
    String raw, {
    String title = '',
    String author = '',
    String publisher = '',
  }) => _limited(() async {
    final code = isbn13(raw);
    final result = <CoverOption>[];
    if (code != null) {
      for (final source in CoverSource.values) {
        final bytes = await _sources.fetch(source, code);
        if (bytes != null &&
            !result.any((item) => listEquals(item.bytes, bytes))) {
          result.add((bytes: bytes, source: source.label));
        }
      }
    }
    if (result.length < 4 && title.trim().length >= 3) {
      final extra = await _sources.byMetadata(
        title: title,
        author: author,
        publisher: publisher,
      );
      for (final item in extra) {
        if (!result.any((existing) => listEquals(existing.bytes, item.bytes))) {
          result.add(item);
        }
        if (result.length >= 6) break;
      }
    }
    return result;
  });
}
