import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'rss_stub.dart' if (dart.library.io) 'rss.dart';

typedef FrameWindowSummary = ({
  int frames,
  int slowFrames,
  int severeFrames,
  int averageUs,
  int p50Us,
  int p95Us,
  int worstUs,
});

FrameWindowSummary summarizeFrameWindow(
  List<int> costsUs, {
  required int budgetUs,
}) {
  if (costsUs.isEmpty) {
    throw ArgumentError.value(costsUs, 'costsUs', 'must not be empty');
  }
  final sorted = [...costsUs]..sort();
  final total = sorted.fold<int>(0, (sum, value) => sum + value);
  final p50Index = (sorted.length * .50).ceil() - 1;
  final p95Index = (sorted.length * .95).ceil() - 1;
  return (
    frames: sorted.length,
    slowFrames: sorted.where((value) => value > budgetUs).length,
    severeFrames: sorted.where((value) => value > budgetUs * 2).length,
    averageUs: total ~/ sorted.length,
    p50Us: sorted[p50Index],
    p95Us: sorted[p95Index],
    worstUs: sorted.last,
  );
}

void monitorFrames() {
  if (!const bool.fromEnvironment('PROFILE_FRAMES')) return;
  final costs = <int>[];
  WidgetsBinding.instance.addTimingsCallback((batch) {
    final screens = WidgetsBinding.instance.platformDispatcher.displays;
    final hz = screens.isEmpty ? 60.0 : screens.first.refreshRate;
    final budgetUs = (1000000 / (hz > 0 ? hz : 60)).round();
    for (final timing in batch) {
      final buildUs = timing.buildDuration.inMicroseconds;
      final rasterUs = timing.rasterDuration.inMicroseconds;
      costs.add(buildUs > rasterUs ? buildUs : rasterUs);
      if (costs.length == 120) {
        final summary = summarizeFrameWindow(costs, budgetUs: budgetUs);
        log(
          'frames=${summary.frames} '
          'slow=${summary.slowFrames} '
          'severe=${summary.severeFrames} '
          'avg_us=${summary.averageUs} '
          'p50_us=${summary.p50Us} '
          'p95_us=${summary.p95Us} '
          'worst_us=${summary.worstUs} '
          'budget_us=$budgetUs hz=$hz rss_bytes=${rss()}',
          name: 'acervo.performance',
        );
        costs.clear();
      }
    }
  });
}
