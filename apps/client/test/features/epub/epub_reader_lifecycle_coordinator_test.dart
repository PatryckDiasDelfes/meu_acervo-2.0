import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_lifecycle_coordinator.dart';

void main() {
  group('EpubReaderLifecycleCoordinator', () {
    late bool active;
    late bool clock;
    late List<String> events;
    late EpubReaderLifecycleCoordinator coordinator;

    setUp(() {
      active = true;
      clock = true;
      events = [];
      coordinator = EpubReaderLifecycleCoordinator(
        isActive: () => active,
        setActive: (value, {required showClock}) {
          active = value;
          events.add('active:$value:$showClock');
        },
        showClock: () => clock,
        setSessionActive: (value) => events.add('session:$value'),
        syncVolumePageTurning: () async => events.add('volume'),
        enterImmersiveMode: () async => events.add('immersive'),
        applySavedBrightness: () async => events.add('brightness-apply'),
        flushPosition: () async => events.add('flush'),
        stopAudio: () => events.add('audio-stop'),
        resetApplicationBrightness: () async => events.add('brightness-reset'),
        restoreSystemUi: () async => events.add('system-ui-restore'),
        disposeReader: () async => events.add('reader-dispose'),
        clearPlatformHandler: () => events.add('handler-clear'),
        restoreOrientationOnDispose: () => true,
        restoreOrientation: () async => events.add('orientation-restore'),
      );
    });

    test('pauses reader resources on background transition', () async {
      coordinator.handle(AppLifecycleState.paused);
      await Future<void>.delayed(Duration.zero);

      expect(events, [
        'active:false:true',
        'session:false',
        'volume',
        'flush',
        'audio-stop',
        'brightness-reset',
      ]);
    });

    test('resumes system integrations when app returns', () async {
      active = false;
      coordinator.handle(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);

      expect(events, [
        'active:true:true',
        'session:true',
        'volume',
        'immersive',
        'brightness-apply',
      ]);
    });

    test('ignores duplicate lifecycle notifications', () {
      coordinator.handle(AppLifecycleState.resumed);
      expect(events, isEmpty);
    });

    test(
      'disposes reader resources and restores orientation when needed',
      () async {
        coordinator.dispose();
        await Future<void>.delayed(Duration.zero);

        expect(events, [
          'system-ui-restore',
          'reader-dispose',
          'audio-stop',
          'handler-clear',
          'volume',
          'brightness-reset',
          'orientation-restore',
        ]);
      },
    );
  });
}
