import 'dart:async';
import 'dart:developer' as developer;

import 'package:hive_ce_flutter/hive_flutter.dart';

/// Starts path discovery without delaying the first frame. Each box still
/// waits for Hive to resolve the application directory before touching disk.
abstract final class AppHive {
  static Future<void>? _initialization;
  static bool _enabled = false;

  // Foreground boot enables lazy initialization. Background isolates and
  // tests keep control of their independently configured Hive directory.
  static void enable() => _enabled = true;

  static Future<void>? get _ready {
    if (_enabled) start();
    return _initialization;
  }

  static void start() {
    if (_initialization != null) return;
    final initialization = Hive.initFlutter();
    _initialization = initialization;
    unawaited(
      initialization.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          developer.log(
            'Falha ao iniciar armazenamento local',
            name: 'app.storage',
            error: error,
            stackTrace: stack,
          );
        },
      ),
    );
  }

  static Future<Box<E>> openBox<E>(String name) async {
    await _ready;
    return Hive.openBox<E>(name);
  }

  static Future<LazyBox<E>> openLazyBox<E>(String name) async {
    await _ready;
    return Hive.openLazyBox<E>(name);
  }

  static Future<bool> boxExists(String name) async {
    await _ready;
    return Hive.boxExists(name);
  }
}
