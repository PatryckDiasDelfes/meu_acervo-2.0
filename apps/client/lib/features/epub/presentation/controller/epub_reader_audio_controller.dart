import 'package:flutter/foundation.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Coordena a execução de TTS sem depender da árvore de widgets.
class EpubReaderAudioController {
  EpubReaderAudioController({
    required this.engine,
    required this.audio,
    required this.preferences,
    required this.isActive,
    required this.onChanged,
  });

  final EpubController engine;
  final FlutterTts audio;
  final EpubReaderPreferences Function() preferences;
  final bool Function() isActive;
  final VoidCallback onChanged;

  static const int _maxChunkLength = 3500;
  bool _speaking = false;
  bool _paused = false;
  bool _stopRequested = false;
  int _generation = 0;

  bool _isCurrentOperation(int generation) =>
      generation == _generation && !_stopRequested && isActive();
  String _text = '';
  String _currentChunk = '';
  int _nextChunkOffset = 0;
  int _currentChunkOffset = 0;
  String? _spokenWord;

  bool get isSpeaking => _speaking;
  bool get isPaused => _paused;
  String? get spokenWord => _spokenWord;

  void _notify() {
    if (isActive()) onChanged();
  }

  void initialize() {
    audio.setStartHandler(() {
      _speaking = true;
      _notify();
    });
    audio.setProgressHandler((text, startOffset, endOffset, word) {
      _currentChunk = text;
      _currentChunkOffset = endOffset.clamp(0, text.length);
      _spokenWord = word;
      _notify();
    });
    audio.setCompletionHandler(() {
      if (!_stopRequested && !_paused && _nextChunkOffset >= _text.length) {
        _speaking = false;
        _spokenWord = null;
        _notify();
      }
    });
    audio.setErrorHandler((message) {
      _speaking = false;
      _paused = false;
      _spokenWord = null;
      _notify();
    });
  }

  Future<List<Map<String, dynamic>>> availableVoices() async {
    final rawVoices = await audio.getVoices;
    final voices =
        rawVoices
            .whereType<Map>()
            .map((voice) => Map<String, dynamic>.from(voice))
            .where(
              (voice) =>
                  (voice['name'] as String?)?.isNotEmpty == true &&
                  (voice['locale'] as String?)?.isNotEmpty == true,
            )
            .toList()
          ..sort((a, b) {
            final locale = (a['locale'] as String).compareTo(
              b['locale'] as String,
            );
            return locale != 0
                ? locale
                : (a['name'] as String).compareTo(b['name'] as String);
          });
    return voices;
  }

  Future<void> setVoice({required String name, required String locale}) =>
      audio.setVoice({'name': name, 'locale': locale});

  /// Atualiza a taxa usada nos próximos segmentos da fala em andamento.
  Future<void> updateSpeechRate(double value) => audio.setSpeechRate(value);

  Future<void> _speakRemaining(int generation) async {
    while (_nextChunkOffset < _text.length &&
        _isCurrentOperation(generation) &&
        !_paused) {
      final start = _nextChunkOffset;
      var end = (start + _maxChunkLength).clamp(0, _text.length).toInt();
      if (end < _text.length) {
        final boundary = _text.lastIndexOf(RegExp(r'\s'), end);
        if (boundary > start + 500) end = boundary;
      }
      _currentChunk = _text.substring(start, end);
      _currentChunkOffset = 0;
      _nextChunkOffset = end;
      await audio.speak(_currentChunk);
      if (!_isCurrentOperation(generation)) return;
    }
    if (_isCurrentOperation(generation) && !_paused) {
      _speaking = false;
      _spokenWord = null;
      _notify();
    }
  }

  /// Retorna uma mensagem localizada se o texto não puder ser lido.
  Future<String?> start() async {
    final generation = ++_generation;
    // Encerra qualquer execução anterior antes de preparar uma nova página.
    // O token impede que a conclusão tardia da fala anterior altere o novo estado.
    _stopRequested = true;
    _paused = false;
    _speaking = false;
    _spokenWord = null;
    try {
      await audio.stop();
      if (generation != _generation || !isActive()) return null;
      _stopRequested = false;
      final extracted = await engine.extractCurrentPageText();
      if (!_isCurrentOperation(generation)) return null;
      final text = extracted.text?.trim() ?? '';
      if (text.isEmpty) {
        return 'Não foi possível extrair o texto desta página.';
      }

      _text = text;
      _currentChunk = '';
      _currentChunkOffset = 0;
      _nextChunkOffset = 0;
      _paused = false;

      final currentPreferences = preferences();
      final voiceName = currentPreferences.ttsVoiceName;
      final voiceLocale = currentPreferences.ttsVoiceLocale;
      if (voiceName != null && voiceLocale != null) {
        await audio.setVoice({'name': voiceName, 'locale': voiceLocale});
      } else {
        // O idioma do aparelho nem sempre acompanha o idioma do livro.
        // O padrão do aplicativo é pt-BR; a voz escolhida pelo usuário tem
        // prioridade quando houver uma preferência explícita.
        await audio.setLanguage('pt-BR');
      }
      await audio.setSpeechRate(currentPreferences.speechRate);
      await audio.awaitSpeakCompletion(true);
      if (!_isCurrentOperation(generation)) return null;

      _speaking = true;
      _spokenWord = 'Preparando leitura…';
      _notify();
      await _speakRemaining(generation);
      return null;
    } catch (_) {
      if (generation == _generation) {
        _speaking = false;
        _paused = false;
        _spokenWord = null;
        _notify();
      }
      return 'A leitura em voz alta não está disponível neste dispositivo.';
    }
  }

  Future<void> stop() async {
    ++_generation;
    _stopRequested = true;
    _paused = false;
    _speaking = false;
    _spokenWord = null;
    _notify();
    try {
      await audio.stop();
    } catch (_) {
      // O encerramento do leitor não depende da disponibilidade do motor TTS.
    }
  }

  Future<bool> pause() async {
    if (!_speaking || _paused) return true;
    if (_stopRequested || !isActive()) return false;

    final generation = _generation;
    _paused = true;
    try {
      await audio.pause();
      // Uma pausa pode concluir depois de Stop, de uma nova leitura ou de
      // uma retomada. Nesse caso, não sobrescreve o estado mais recente.
      if (!_isCurrentOperation(generation) || !_paused) return false;
      _spokenWord = 'Leitura pausada';
      _notify();
      return true;
    } catch (_) {
      if (generation == _generation && !_stopRequested) {
        _paused = false;
      }
      return false;
    }
  }

  Future<bool> resume() async {
    if (!_speaking || !_paused || _stopRequested) return false;
    final generation = ++_generation;
    _paused = false;
    try {
      final currentChunk = _currentChunk;
      if (currentChunk.isNotEmpty) {
        final offset = _currentChunkOffset.clamp(0, currentChunk.length);
        final resumeText =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? currentChunk
            : currentChunk.substring(offset);
        _currentChunk = resumeText;
        _currentChunkOffset = 0;
        if (resumeText.isNotEmpty) await audio.speak(resumeText);
      }
      if (!_isCurrentOperation(generation) || _paused) return true;
      await _speakRemaining(generation);
      return true;
    } catch (_) {
      if (generation == _generation) {
        _speaking = false;
        _paused = false;
        _spokenWord = null;
        _notify();
      }
      return false;
    }
  }
}
