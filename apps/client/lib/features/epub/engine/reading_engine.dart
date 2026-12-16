import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:hive_ce/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/epub_position_sync.dart';
import '../presentation/pages/epub_reader_page.dart';
import 'foliate_page.dart';

class ReadingSession {
  const ReadingSession(
    this.book,
    this.box,
    this.hash,
    this.account,
    this.viewerOverride,
    this.pageOverride,
  );
  final Map<String, dynamic> book;
  final Box<dynamic> box;
  final String hash, account;
  final Widget? viewerOverride, pageOverride;

  String? get localPosition {
    final value = book['foliateHash'] == hash
        ? book['foliateCfi']
        : book['positionContentHash'] == hash
        ? book['cfi']
        : null;
    return value is String && value.startsWith('epubcfi(') ? value : null;
  }

  Future<void> saveLocal(String cfi) async {
    final id = book['id'];
    final latest = box.get(id);
    if (latest is! Map || latest['sha256'] != hash) {
      throw StateError('Arquivo alterado');
    }
    if (latest['foliateCfi'] == cfi && latest['foliateHash'] == hash) return;
    await box.put(id, {...latest, 'foliateCfi': cfi, 'foliateHash': hash});
  }
}

abstract interface class ReadingEngine {
  Widget build(ReadingSession session);
}

class FoliateReader implements ReadingEngine {
  const FoliateReader();
  @override
  Widget build(ReadingSession session) {
    final bytes = session.book['bytes'] as List;
    return FoliatePage(
      bytes: bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>()),
      position: session.localPosition,
      save: session.saveLocal,
    );
  }
}

class ClassicReader implements ReadingEngine {
  const ClassicReader();
  @override
  Widget build(ReadingSession session) {
    EpubPositionSync? sync;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser?.id == session.account) {
        sync = EpubPositionSync(client, session.account, session.hash);
      }
    } catch (_) {
      /* Offline. */
    }
    return session.pageOverride ??
        EpubReaderPage(
          book: session.book,
          box: session.box,
          positionSync: sync,
          readerViewOverride: session.viewerOverride,
        );
  }
}
