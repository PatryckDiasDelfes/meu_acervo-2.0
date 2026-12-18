import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_reading_activity_coordinator.dart';

void main() {
  group('EpubReaderReadingActivityCoordinator', () {
    late bool mounted;
    late bool applyingDisplay;
    late bool speaking;
    late List<String> events;
    late EpubReaderReadingActivityCoordinator<int> coordinator;

    setUp(() {
      mounted = true;
      applyingDisplay = false;
      speaking = false;
      events = [];
      coordinator = EpubReaderReadingActivityCoordinator<int>(
        isMounted: () => mounted,
        isApplyingDisplay: () => applyingDisplay,
        isSpeaking: () => speaking,
        stopAudio: () async => events.add('audio-stop'),
        readProgress: (location) => location / 100,
        onProgressChanged: (progress) => events.add('progress:$progress'),
        savePosition: (location) async => events.add('save:$location'),
      );
    });

    test('ignores relocation after the page is unmounted', () async {
      mounted = false;

      coordinator.handle(42);
      await Future<void>.delayed(Duration.zero);

      expect(events, isEmpty);
    });

    test('ignores display reflow because it is not reading activity', () async {
      applyingDisplay = true;

      coordinator.handle(42);
      await Future<void>.delayed(Duration.zero);

      expect(events, isEmpty);
    });

    test('updates progress and persists a normal relocation', () async {
      coordinator.handle(42);
      await Future<void>.delayed(Duration.zero);

      expect(events, ['progress:0.42', 'save:42']);
    });

    test('stops speech before recording a new reading position', () async {
      speaking = true;

      coordinator.handle(42);
      await Future<void>.delayed(Duration.zero);

      expect(events, ['audio-stop', 'progress:0.42', 'save:42']);
    });
  });
}
