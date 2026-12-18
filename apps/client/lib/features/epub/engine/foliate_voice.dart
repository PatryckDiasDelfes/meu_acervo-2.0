import 'package:flutter_tts/flutter_tts.dart';

class FoliateVoice {
  FoliateVoice(this.onFailure);
  final void Function() onFailure;
  bool disposed = false;
  void dispose() {
    if (disposed) return;
    disposed = true;
    if (speech != null) speak('');
  }

  FlutterTts? speech;
  int voiceGeneration = 0;
  Future<void> speak(String text) async {
    final generation = ++voiceGeneration;
    try {
      final tts = speech ??= FlutterTts();
      await tts.stop();
      if (text.isEmpty || disposed || generation != voiceGeneration) return;
      await tts.setLanguage('pt-BR');
      if (!disposed && generation == voiceGeneration) await tts.speak(text);
    } catch (_) {
      if (!disposed && generation == voiceGeneration) onFailure();
    }
  }
}
