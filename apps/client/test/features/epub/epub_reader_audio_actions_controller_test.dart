import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_audio_actions_controller.dart';

void main() {
  group('EpubReaderAudioActionsController', () {
    late EpubReaderPreferences currentPreferences;
    late List<String> messages;
    late bool speaking;
    late bool pauseResult;
    late bool resumeResult;
    late String? startError;
    late String? setVoiceName;
    late String? setVoiceLocale;
    late EpubReaderPreferences? updatedPreferences;
    late EpubReaderAudioActionsController controller;

    setUp(() {
      currentPreferences = const EpubReaderPreferences();
      messages = [];
      speaking = false;
      pauseResult = true;
      resumeResult = true;
      startError = null;
      setVoiceName = null;
      setVoiceLocale = null;
      updatedPreferences = null;
      controller = EpubReaderAudioActionsController(
        availableVoices: () async => [
          {'name': 'Voz PT-BR', 'locale': 'pt-BR'},
        ],
        setVoice: ({required name, required locale}) async {
          setVoiceName = name;
          setVoiceLocale = locale;
        },
        pauseAudio: () async => pauseResult,
        resumeAudio: () async => resumeResult,
        isSpeaking: () => speaking,
        stopAudio: () async {
          speaking = false;
        },
        startAudio: () async => startError,
        preferences: () => currentPreferences,
        updatePreferences: (value) async {
          updatedPreferences = value;
          currentPreferences = value;
        },
        chooseVoice: (voices, selectedName, selectedLocale) async =>
            voices.first,
        isMounted: () => true,
        onMessage: messages.add,
      );
    });

    test('seleciona voz e persiste a preferência', () async {
      await controller.chooseVoiceForReader();

      expect(setVoiceName, 'Voz PT-BR');
      expect(setVoiceLocale, 'pt-BR');
      expect(updatedPreferences?.ttsVoiceName, 'Voz PT-BR');
      expect(updatedPreferences?.ttsVoiceLocale, 'pt-BR');
      expect(messages, isEmpty);
    });

    test('informa quando não há vozes disponíveis', () async {
      controller = EpubReaderAudioActionsController(
        availableVoices: () async => [],
        setVoice: ({required name, required locale}) async {},
        pauseAudio: () async => true,
        resumeAudio: () async => true,
        isSpeaking: () => false,
        stopAudio: () async {},
        startAudio: () async => null,
        preferences: () => currentPreferences,
        updatePreferences: (_) async {},
        chooseVoice: (_, __, ___) async => null,
        isMounted: () => true,
        onMessage: messages.add,
      );

      await controller.chooseVoiceForReader();

      expect(messages, ['Nenhuma voz TTS foi encontrada no aparelho.']);
    });

    test(
      'mostra mensagens quando pause ou resume não são suportados',
      () async {
        pauseResult = false;
        resumeResult = false;

        await controller.pause();
        await controller.resume();

        expect(messages, [
          'A pausa não está disponível nesta versão do motor de voz.',
          'Não foi possível retomar a leitura em voz alta.',
        ]);
      },
    );

    test('interrompe fala ativa e apresenta falha ao iniciar', () async {
      speaking = true;
      await controller.toggle();
      expect(speaking, isFalse);

      startError = 'Falha ao iniciar';
      await controller.toggle();

      expect(messages, ['Falha ao iniciar']);
    });
  });
}
