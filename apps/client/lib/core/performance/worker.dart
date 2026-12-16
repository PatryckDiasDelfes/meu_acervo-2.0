import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Reuse one isolate during a burst. Never retain messages after a request.
class BurstWorker<I, O> {
  BurstWorker(this.transform);
  final O Function(I) transform;
  Future<SendPort>? _port;
  Isolate? _isolate;
  Timer? _idle;
  int _busy = 0;
  Future<SendPort> _start() async {
    final ready = ReceivePort();
    try {
      _isolate = await Isolate.spawn(_listen, (ready.sendPort, transform));
      return await ready.first.timeout(const Duration(seconds: 10)) as SendPort;
    } finally {
      ready.close();
    }
  }

  static void _listen((SendPort, Function) config) {
    final requests = ReceivePort();
    config.$1.send(requests.sendPort);
    requests.listen((message) {
      final (send, data) = message as (SendPort, dynamic);
      try {
        send.send((true, config.$2(data)));
      } catch (_) {
        send.send((false, null));
      }
    });
  }

  void _stop() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _port = null;
  }

  Future<O> run(I input) async {
    if (kIsWeb) return transform(input);
    _busy++;
    _idle?.cancel();
    final reply = ReceivePort();
    bool failed = false;
    try {
      final port = await (_port ??= _start());
      port.send((reply.sendPort, input));
      final (ok, value) = await reply.first.timeout(
        const Duration(seconds: 30),
      ) as (bool, dynamic);
      if (!ok) throw StateError('Falha na indexação');
      return value as O;
    } catch (_) {
      failed = true;
      return compute(transform, input);
    } finally {
      reply.close();
      if (--_busy == 0) {
        if (failed) {
          _stop();
        } else {
          _idle = Timer(const Duration(seconds: 20), _stop);
        }
      }
    }
  }
}
