import 'dart:async';

import '../../reading/data/epub_meter.dart';
import '../data/epub_position_sync.dart';

/// Local commits outlive the WebView. Only uploads depend on network access.
class FoliateMeterSession {
  FoliateMeterSession(
    this.account,
    this.hash,
    this.remote,
    this.onFailure, {
    Future<EpubMeter>? history,
  }) : _provided = history;
  final String account, hash;
  final EpubPositionSync? remote;
  final void Function() onFailure;
  final Future<EpubMeter>? _provided;
  late final history = _provided ?? EpubMeter.open(account);
  late final dwell = ReadingDwell(record);
  Timer? _upload;
  bool _closed = false, _active = true;
  Future<void> _uploads = Future.value();

  Future<void> record(ReadingSpan span) async {
    if (_closed) return;
    final at = DateTime.now();
    try {
      final meter = await history;
      await meter.record(hash, span, at, enqueue: remote != null);
      if (remote == null) return;
      if (_closed || !_active) {
        unawaited(sync());
      } else {
        _upload ??= Timer(const Duration(minutes: 1), sync);
      }
    } catch (_) {
      if (!_closed) onFailure();
    }
  }

  Future<void> sync() {
    _upload?.cancel();
    _upload = null;
    if (remote == null) return Future.value();
    return _uploads = _uploads.then((_) => _exchange());
  }

  Future<void> _exchange() async {
    final remote = this.remote!;
    try {
      final meter = await history;
      await meter.reconcile(hash, (after, events) async {
        if (remote.client.auth.currentUser?.id != remote.accountId) return [];
        return await remote.client
            .rpc<List>(
              'sync_epub_meter',
              params: {
                'p_owner': remote.accountId,
                'p_book': remote.hash,
                'p_after': after,
                'p_events': events,
              },
            )
            .timeout(const Duration(seconds: 6));
      });
    } catch (_) {
      // Keep unacknowledged spans in the local journal.
    }
  }

  void active(bool value) {
    if (_closed) return;
    _active = value;
    dwell.active(value);
    if (!value && _upload != null) unawaited(sync());
  }

  void dispose() {
    _closed = true;
    dwell.dispose();
    if (_upload != null) unawaited(sync());
  }
}
