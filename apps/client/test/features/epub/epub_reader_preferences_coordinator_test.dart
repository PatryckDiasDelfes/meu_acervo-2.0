import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/controllers/reader/\n    epub_reader_preferences_coordinator.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

void main() {
  group('EpubReaderPreferencesCoordinator', () {
    late EpubReaderPreferences preferences;
    late List<String> events;
    late bool speaking;
    late bool mounted;
    late EpubReaderPreferencesCoordinator coordinator;

    setUp(() {
      preferences = const EpubReaderPreferences();
      events = [];
      speaking = false;
      mounted = true;
      coordinator = EpubReaderPreferencesCoordinator(
        readPreferences: () => preferences,
        previewDisplay: (value) {
          preferences = value;
          events.add('preview');
        },
        updateDisplay: (value) async {
          preferences = value;
          events.add('persist');
        },
        syncClock: ({required showClock}) => events.add('clock:$showClock'),
        isSpeaking: () => speaking,
        updateSpeechRate: (rate) async => events.add('speech:$rate'),
        isMounted: () => mounted,
        isWeb: false,
        currentOrientation: () => Orientation.portrait,
        applyOrientation: (lock, orientation) async {
          events.add('orientation:$lock:$orientation');
        },
        resetDisplaySettings: () async => events.add('reset-display'),
        restoreOrientation: () async => events.add('restore-orientation'),
      );
    });

    test('previews without persisting and synchronizes speech rate live', () {
      speaking = true;
      final next = preferences.copyWith(speechRate: 0.7, showClock: true);

      coordinator.preview(next);

      expect(preferences.speechRate, 0.7);
      expect(events, ['preview', 'clock:true', 'speech:0.7']);
      expect(events, isNot(contains('persist')));
    });

    test(
      'persists changes and synchronizes the clock after persistence',
      () async {
        final next = preferences.copyWith(showClock: true);

        await coordinator.update(next);

        expect(events, ['persist', 'clock:true']);
      },
    );

    test('applies orientation only after preference persistence', () async {
      await coordinator.setOrientationLock(EpubReaderOrientationLock.current);

      expect(events, [
        'persist',
        'clock:false',
        'orientation:EpubReaderOrientationLock.current:Orientation.portrait',
      ]);
    });

    test('does not change orientation on web', () async {
      final webCoordinator = EpubReaderPreferencesCoordinator(
        readPreferences: () => preferences,
        previewDisplay: (_) {},
        updateDisplay: (_) async {},
        syncClock: ({required showClock}) {},
        isSpeaking: () => false,
        updateSpeechRate: (_) async {},
        isMounted: () => true,
        isWeb: true,
        currentOrientation: () => Orientation.portrait,
        applyOrientation: (_, _) async => fail('must not apply orientation'),
        resetDisplaySettings: () async {},
        restoreOrientation: () async {},
      );

      await webCoordinator.setOrientationLock(
        EpubReaderOrientationLock.current,
      );
    });

    test(
      'reset restores both display settings and system orientation',
      () async {
        await coordinator.reset();

        expect(events, ['reset-display', 'restore-orientation']);
      },
    );

    test('ignores updates after the page is unmounted', () async {
      mounted = false;

      coordinator.preview(preferences.copyWith(showClock: true));
      await coordinator.update(preferences.copyWith(showClock: true));

      expect(events, isEmpty);
    });
  });
}
