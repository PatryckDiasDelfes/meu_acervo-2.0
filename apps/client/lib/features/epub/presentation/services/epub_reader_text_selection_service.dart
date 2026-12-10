import 'package:flutter/services.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';

enum EpubReaderTextActionResult {
  opened,
  copiedFallback,
  invalidWord,
  tooLong,
  failed,
}

/// Executa ações externas sobre o trecho selecionado sem depender da UI.
class EpubReaderTextSelectionService {
  const EpubReaderTextSelectionService({required MethodChannel channel})
    : _channel = channel;

  final MethodChannel _channel;

  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }

  Future<EpubReaderTextActionResult> share({
    required String text,
    required String title,
    required bool isWeb,
  }) async {
    if (!isWeb) {
      try {
        await _channel.invokeMethod<void>('shareSelectedText', {
          'text': text,
          'title': title,
        });
        return EpubReaderTextActionResult.opened;
      } on PlatformException {
        // Usa a área de transferência como fallback.
      } on MissingPluginException {
        // Plataformas sem implementação nativa usam o mesmo fallback.
      }
    }
    await copy(text);
    return EpubReaderTextActionResult.copiedFallback;
  }

  Future<EpubReaderTextActionResult> lookup({
    required String text,
    required bool translate,
  }) async {
    if (!translate &&
        !RegExp(
          r"^[\\p{L}][\\p{L}\\p{M}'’-]{0,79}$",
          unicode: true,
        ).hasMatch(text)) {
      return EpubReaderTextActionResult.invalidWord;
    }
    if (translate && text.length > 1500) {
      return EpubReaderTextActionResult.tooLong;
    }

    final uri = translate
        ? Uri.https('translate.google.com', '/', {
            'sl': 'auto',
            'tl': 'pt',
            'text': text,
            'op': 'translate',
          })
        : Uri.https('www.dicio.com.br', '/pesquisa.php', {'q': text});
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return EpubReaderTextActionResult.opened;
      }
    } catch (_) {
      // Alguns aparelhos não possuem aplicativo/navegador compatível.
    }
    return EpubReaderTextActionResult.failed;
  }
}
