import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Orquestra as ações de interface relacionadas à leitura em voz alta.
class EpubReaderAudioActionsController {
  EpubReaderAudioActionsController({
    required this.availableVoices,
    required this.setVoice,
    required this.pauseAudio,
    required this.resumeAudio,
    required this.isSpeaking,
    required this.stopAudio,
    required this.startAudio,
    required this.preferences,
    required this.updatePreferences,
    required this.chooseVoice,
    required this.isMounted,
    required this.onMessage,
  });

  final Future<List<Map<String, dynamic>>> Function() availableVoices;
  final Future<void> Function({required String name, required String locale})
      setVoice;
  final Future<bool> Function() pauseAudio;
  final Future<bool> Function() resumeAudio;
  final bool Function() isSpeaking;
  final Future<void> Function() stopAudio;
  final Future<String?> Function() startAudio;
  final EpubReaderPreferences Function() preferences;
  final Future<void> Function(EpubReaderPreferences value) updatePreferences;
  final Future<Map<String, dynamic>?> Function(
    List<Map<String, dynamic>> voices,
    String? selectedName,
    String? selectedLocale,
  ) chooseVoice;
  final bool Function() isMounted;
  final void Function(String message) onMessage;

  Future<void> chooseVoiceForReader() async {
    try {
      final voices = await availableVoices();
      if (!isMounted()) return;
      if (voices.isEmpty) {
        onMessage('Nenhuma voz TTS foi encontrada no aparelho.');
        return;
      }

      final current = preferences();
      final selected = await chooseVoice(
        voices,
        current.ttsVoiceName,
        current.ttsVoiceLocale,
      );
      if (selected == null || !isMounted()) return;

      final name = selected['name'] as String;
      final locale = selected['locale'] as String;
      await setVoice(name: name, locale: locale);
      await updatePreferences(
        preferences().copyWith(ttsVoiceName: name, ttsVoiceLocale: locale),
      );
    } catch (_) {
      if (isMounted()) {
        onMessage('Não foi possível carregar as vozes deste aparelho.');
      }
    }
  }

  Future<void> pause() async {
    final paused = await pauseAudio();
    if (!paused && isMounted()) {
      onMessage(
        'A pausa não está disponível nesta versão do motor de voz.',
      );
    }
  }

  Future<void> resume() async {
    final resumed = await resumeAudio();
    if (!resumed && isMounted()) {
      onMessage('Não foi possível retomar a leitura em voz alta.');
    }
  }

  Future<void> toggle() async {
    if (isSpeaking()) {
      await stopAudio();
      return;
    }

    final error = await startAudio();
    if (error != null && isMounted()) onMessage(error);
  }
}
