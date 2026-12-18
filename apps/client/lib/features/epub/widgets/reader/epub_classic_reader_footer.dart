import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:material_ui/material_ui.dart';

import '../../controllers/reader/epub_classic_reader_session.dart';
import 'epub_reader_footer.dart';

class EpubClassicReaderFooter extends StatelessWidget {
  const EpubClassicReaderFooter({
    super.key,
    required this.session,
    required this.revision,
    required this.locationNotifier,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.initialProgress,
    required this.failed,
  });
  final EpubClassicReaderSession session;
  final ValueNotifier<int> revision;
  final ValueNotifier<EpubLocation?> locationNotifier;
  final Color backgroundColor, foregroundColor;
  final double initialProgress;
  final bool failed;

  String get _clockLabel =>
      '${session.lifecycleController.clockNow.hour.toString().padLeft(2, '0')}:${session.lifecycleController.clockNow.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: revision,
      builder: (context, _, _) => ValueListenableBuilder<EpubLocation?>(
        valueListenable: locationNotifier,
        builder: (context, location, _) => EpubReaderFooter(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          progress: location?.progress ?? initialProgress,
          progressDisplay: session.readerController.preferences.progressDisplay,
          locationReady: session.locationCoordinator.isReady,
          pageLabel:
              location != null &&
                  location.chapterPage != null &&
                  location.chapterTotalPages != null
              ? 'Página ${location.chapterPage} de ${location.chapterTotalPages} do capítulo'
              : null,
          ttsSpeaking: session.audioController.isSpeaking,
          spokenWord: session.audioController.spokenWord,
          estimatedRemainingLabel: session.sessionController
              .estimatedRemainingLabel(location?.progress),
          showClock: session.readerController.preferences.showClock,
          clockLabel: _clockLabel,
          failed: failed,
          onPrevious: session.readerController.engine.prev,
          onNext: session.readerController.engine.next,
        ),
      ),
    );
  }
}
