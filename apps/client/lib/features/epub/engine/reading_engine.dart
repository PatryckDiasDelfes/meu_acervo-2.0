import '../data/range_source.dart';
import 'foliate_store.dart';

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
        : (book['positionContentHash'] == hash ||
              (book['positionContentHash'] == null && book['sha256'] == hash))
        ? book['cfi']
        : null;
    return value is String &&
            value.startsWith('epubcfi(') &&
            value.endsWith(')')
        ? value
        : null;
  }
}

abstract interface class ReadingEngine {
  Widget build(ReadingSession session);
}

class FoliateReader implements ReadingEngine {
  const FoliateReader([this.source]);
  final RangeSource? source;
  @override
  Widget build(ReadingSession session) {
    final bytes = source == null ? session.book['bytes'] as List : Uint8List(0);
    EpubPositionSync? sync;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser?.id == session.account) {
        sync = EpubPositionSync(
          client,
          session.account,
          FoliateStore.syncKey(session.hash),
        );
      }
    } catch (_) {
      /* Visitante offline. */
    }
    return FoliatePage(
      engine: PlatformTransport(source),
      account: session.account,
      bytes: bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>()),
      position: session.localPosition,
      store: FoliateStore(
        session.box,
        session.book['id'] as String,
        session.hash,
        sync,
      ),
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
