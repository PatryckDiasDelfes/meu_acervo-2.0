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
    if (b['foliateStateHash'] != hash) return {};
    return Map<String, dynamic>.from(b['foliateState'] as Map);
  }

  Future<void> change(Map data) async {
    final state = settings;
    final prefs = data['prefs'];
    if (prefs is Map && prefs['size'] is int && prefs['dark'] is bool) {
      state['size'] = (prefs['size'] as int).clamp(70, 200);
      state['dark'] = prefs['dark'];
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
      final result = await service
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
