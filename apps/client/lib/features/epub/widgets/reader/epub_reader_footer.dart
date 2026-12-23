import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Rodapé compacto do leitor, isolado para manter a página focada em composição.
class EpubReaderFooter extends StatelessWidget {
  const EpubReaderFooter({
    super.key,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.progress,
    required this.progressDisplay,
    required this.locationReady,
    required this.pageLabel,
    required this.ttsSpeaking,
    required this.spokenWord,
    required this.estimatedRemainingLabel,
    required this.showClock,
    required this.clockLabel,
    required this.failed,
    required this.onPrevious,
    required this.onNext,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final double progress;
  final EpubReaderProgressDisplay progressDisplay;
  final bool locationReady;
  final String? pageLabel;
  final bool ttsSpeaking;
  final String? spokenWord;
  final String? estimatedRemainingLabel;
  final bool showClock;
  final String clockLabel;
  final bool failed;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final safeProgress = progress.isFinite
        ? progress.clamp(0.0, 1.0).toDouble()
        : 0.0;
    return Material(
      color: backgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (ttsSpeaking && spokenWord != null)
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Lendo: $spokenWord',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (progressDisplay != EpubReaderProgressDisplay.hidden)
                LinearProgressIndicator(
                  value: locationReady ? safeProgress : null,
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                  minHeight: 3,
                  color: foregroundColor,
                  backgroundColor: foregroundColor.withValues(alpha: 0.12),
                ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: failed ? null : onPrevious,
                    icon: Icon(Icons.chevron_left, color: foregroundColor),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          switch (progressDisplay) {
                            EpubReaderProgressDisplay.hidden => '',
                            EpubReaderProgressDisplay.timeRemaining =>
                              estimatedRemainingLabel ?? 'Calculando ritmo…',
                            EpubReaderProgressDisplay.location =>
                              locationReady
                                  ? '${(safeProgress * 100).round()}% lido'
                                  : 'Calculando progresso…',
                          },
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: foregroundColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (pageLabel != null)
                          Text(
                            pageLabel!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: foregroundColor.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (showClock)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        clockLabel,
                        style: TextStyle(color: foregroundColor, fontSize: 12),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Próxima página',
                    onPressed: failed ? null : onNext,
                    icon: Icon(Icons.chevron_right, color: foregroundColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
