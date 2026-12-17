import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';

import '../data/epub_position_sync.dart';

class FoliateStore {
  FoliateStore(this.box, this.id, this.hash, this.sync);
  final Box<dynamic> box;
  final String id, hash;
  final EpubPositionSync? sync;
  static String syncKey(String hash) =>
      sha256.convert(utf8.encode('foliate:v1:$hash')).toString();

  Map<String, dynamic> get latest {
    final value = box.get(id);
    if (value is! Map || value['sha256'] != hash) {
      throw StateError('Arquivo alterado');
    }
    return Map<String, dynamic>.from(value);
  }

  Map<String, dynamic> get settings {
    final b = latest;
    final state = b['foliateStateHash'] == hash && b['foliateState'] is Map
        ? Map<String, dynamic>.from(b['foliateState'])
        : <String, dynamic>{};
    if (state['legacyImported'] == true ||
        (b['positionContentHash'] != null &&
            b['positionContentHash'] != hash)) {
      return state;
    }
    final marks = List<Map>.from(state['marks'] ?? []);
    final seen = marks.map((m) => m['value']).toSet();
    if (b['annotations'] case final List entries) {
      for (final m in entries.whereType<Map>()) {
        final cfi = m['cfi'];
        if (cfi is! String ||
            !cfi.startsWith('epubcfi(') ||
            !cfi.endsWith(')') ||
            !seen.add(cfi)) {
          continue;
        }
        marks.add({
          'value': cfi,
          'index': -1,
          if (m['type'] == 'underline') 'type': 'underline',
          if (m['color'] is int) 'color': m['color'],
          'text': m['text']?.toString() ?? '',
          'note': m['note']?.toString() ?? '',
        });
      }
    }
    return {
      ...state,
      'legacyImported': true,
      'marks': marks,
      'bookmarks': [
        if (b['bookmarks'] case final List entries)
          for (final m in entries.whereType<Map>())
            if (m['cfi'] case final String cfi
                when cfi.startsWith('epubcfi(') && cfi.endsWith(')'))
              cfi,
      ],
    };
  }

  Map<String, dynamic> get readerState {
    final b = latest;
    final progress = b['foliateHash'] == hash
        ? b['foliateProgress']
        : b['positionContentHash'] == null || b['positionContentHash'] == hash
        ? b['progress']
        : null;
    return {
      ...settings,
      if (progress is num && progress.isFinite && progress > 0)
        'fraction': progress.clamp(0.0, 0.999999),
    };
  }

  Future<void> change(Map data) async {
    final state = settings;
    final prefs = data['prefs'];
    if (data['bookmark'] case final String cfi) {
      if (!cfi.startsWith('epubcfi(') ||
          !cfi.endsWith(')') ||
          cfi.length > 4096) {
        return;
      }
      final list = List<String>.from(state['bookmarks'] ?? []);
      if (!list.remove(cfi)) list.add(cfi);
      state['bookmarks'] = list;
    } else if (prefs is Map && prefs['size'] is int && prefs['dark'] is bool) {
      state['size'] = (prefs['size'] as int).clamp(70, 200);
      state['dark'] = prefs['dark'];
      const limits = {
        'paper': 3,
        'font': 2,
        'spacing': 2,
        'margins': 2,
        'align': 2,
      };
      for (final entry in limits.entries) {
        final value = prefs[entry.key];
        if (value is int && value >= 0 && value <= entry.value) {
          state[entry.key] = value;
        }
      }
    } else {
      final mark = data['mark'];
      final key = mark is Map ? mark['value'] : data['remove'];
      if (key is! String || !key.startsWith('epubcfi(') || !key.endsWith(')')) {
        return;
      }
      final marks = List<Map>.from(state['marks'] ?? []);
      marks.removeWhere((m) => m['value'] == key);
      if (mark is Map) {
        if (mark['text'] is! String ||
            mark['note'] is! String ||
            mark['index'] is! int) {
          return;
        }
        marks.add(Map<String, dynamic>.from(mark));
      }
      state['marks'] = marks;
    }
    await box.put(id, {
      ...latest,
      'foliateStateHash': hash,
      'foliateState': state,
    });
  }

  Future<String?> resume(String? fallback) async {
    final service = sync;
    if (service == null) return fallback;
    try {
      final row = latest;
      var result = await service
          .reconcile(
            row['foliateHash'] == hash
                ? {
                    'cfi': row['foliateCfi'],
                    'progress': row['foliateProgress'] ?? 0.0,
                    'positionChangedAt': row['foliateTime'],
                  }
                : {},
          )
          .timeout(const Duration(milliseconds: 1500));
      // The old namespace is read-only and only used on a fresh installation.
      if (result['cfi'] == null &&
          fallback == null &&
          row['foliateHash'] != hash &&
          (row['progress'] ?? 0) == 0) {
        result = await EpubPositionSync(
          service.client,
          service.accountId,
          hash,
        ).reconcile({}).timeout(const Duration(milliseconds: 1000));
      }
      final cfi = result['cfi'];
      if (cfi is String &&
          cfi.startsWith('epubcfi(') &&
          cfi.endsWith(')') &&
          latest['foliateTime'] == row['foliateTime']) {
        await box.put(id, {
          ...latest,
          'foliateHash': hash,
          'foliateCfi': cfi,
          'foliateTime': result['positionChangedAt'],
          'foliateProgress': result['progress'],
        });
        return cfi;
      }
    } catch (_) {
      /* Retoma o estado local quando offline. */
    }
    return fallback;
  }

  Future<void> save(String cfi, double progress) async {
    final row = latest;
    if (row['foliateCfi'] == cfi && row['foliateHash'] == hash) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await box.put(id, {
      ...row,
      'foliateHash': hash,
      'foliateCfi': cfi,
      'foliateTime': now,
      'foliateProgress': progress,
    });
    final service = sync;
    if (service != null) {
      unawaited(
        service
            .upload({
              'cfi': cfi,
              'progress': progress,
              'positionChangedAt': now,
            })
            .catchError((Object _) {
              /* A próxima abertura reconcilia a posição. */
            }),
      );
    }
  }
}
