import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'rss_stub.dart' if (dart.library.io) 'rss.dart';

void monitorFrames() {
  if (!const bool.fromEnvironment('PROFILE_FRAMES')) return;
  int frames = 0, slow = 0, worst = 0;
  WidgetsBinding.instance.addTimingsCallback((batch) {
    final screens = WidgetsBinding.instance.platformDispatcher.displays;
    final hz = screens.isEmpty ? 60.0 : screens.first.refreshRate;
    final budget = 1000000 / (hz > 0 ? hz : 60);
    for (final timing in batch) {
      final ui = timing.buildDuration.inMicroseconds;
      final raster = timing.rasterDuration.inMicroseconds;
      final cost = ui > raster ? ui : raster;
      if (cost > budget) slow++;
      if (cost > worst) worst = cost;
      if (++frames == 120) {
        log(
          'frames=$frames slow=$slow worst_us=$worst hz=$hz rss_bytes=${rss()}',
          name: 'acervo.performance',
        );
        frames = slow = worst = 0;
      }
    }
  });
}
