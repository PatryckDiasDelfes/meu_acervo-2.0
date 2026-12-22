import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_annotation_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_annotation_coordinator.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_audio_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_audio_actions_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_controls_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_display_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_location_coordinator.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_lifecycle_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_lifecycle_coordinator.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_navigation_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_profile_actions_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_preferences_coordinator.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_session_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_selection_actions_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_system_controller.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_text_selection_controller.dart';
import 'package:meu_acervo/features/epub/services/export/epub_reader_annotation_export_service.dart';
import 'package:meu_acervo/features/epub/services/platform/epub_reader_platform_adapter.dart';
import 'package:meu_acervo/features/epub/services/platform/epub_reader_text_selection_service.dart';

/// Wires the classic reader controllers independently of its widget tree.
class EpubClassicReaderSession {
  EpubClassicReaderSession({
    required this.book,
    required this.box,
    required this.positionSync,
    required this.bookTitle,
    required this.usesPlatformReader,
    required this.showControlsInitially,
    required this.supportsAndroid,
    required this.mounted,
    required this.readerFailed,
    required this.viewerReady,
    required this.viewerGeneration,
    required this.selection,
    required this.brightness,
    required this.orientation,
    required this.onFooterChanged,
    required this.onFlowChanged,
    required this.onChanged,
    required this.stopAudio,
    required this.clearSelection,
    required this.onRelocated,
    required this.onMessage,
    required this.chooseVoice,
    required this.askName,
    required this.confirmDelete,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;
  final EpubPositionSync? positionSync;
  final String bookTitle;
  final bool usesPlatformReader, showControlsInitially, supportsAndroid;
  final bool Function() mounted, readerFailed, viewerReady;
  final int Function() viewerGeneration;
  final EpubTextSelection? Function() selection;
  final Brightness Function() brightness;
  final Orientation Function() orientation;
  final VoidCallback onFooterChanged,
      onFlowChanged,
      onChanged,
      stopAudio,
      clearSelection;
  final ValueChanged<EpubLocation> onRelocated;
  final ValueChanged<String> onMessage;
  final Future<Map<String, dynamic>?> Function(
    List<Map<String, dynamic>>,
    String?,
    String?,
  )
  chooseVoice;
  final EpubReaderProfileAskName askName;
  final EpubReaderProfileConfirmDelete confirmDelete;

  void attachPlatform() => _readerPlatformChannel.setMethodCallHandler(
    systemController.handlePlatformCall,
  );

  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  late final EpubReaderPlatformAdapter platformAdapter =
      EpubReaderPlatformAdapter(
        channel: _readerPlatformChannel,
        supported: usesPlatformReader && supportsAndroid,
      );
  final EpubReaderAnnotationExportService annotationExportService =
      const EpubReaderAnnotationExportService();
  late final EpubReaderTextSelectionService textSelectionService =
      EpubReaderTextSelectionService(channel: _readerPlatformChannel);
  late final EpubReaderTextSelectionController textSelectionController =
      EpubReaderTextSelectionController(
        service: textSelectionService,
        bookTitle: bookTitle,
        isWeb: kIsWeb,
      );
  final EpubReaderSessionController sessionController =
      EpubReaderSessionController();
  late final EpubReaderNavigationController navigationController =
      EpubReaderNavigationController(
        search: (query) => readerController.engine.search(query: query),
        displayCfi: (cfi) => readerController.engine.display(cfi: cfi),
      );
  late final EpubReaderController readerController = EpubReaderController(
    book: book,
    library: box,
    positionSync: positionSync,
  );
  late final EpubReaderSystemController systemController =
      EpubReaderSystemController(
        isWeb: kIsWeb,
        supportsImmersiveMode: supportsAndroid && usesPlatformReader,
        volumePageTurningEnabled: () =>
            readerController.preferences.volumePageTurning,
        isPaginated: () =>
            readerController.preferences.flow == EpubReaderFlow.paginated,
        readerFailed: () => readerFailed(),
        onNextPage: readerController.engine.next,
        onPreviousPage: readerController.engine.prev,
      );
  late final EpubReaderDisplayController displayController =
      EpubReaderDisplayController(
        reader: readerController,
        platform: platformAdapter,
        isMounted: mounted,
        isActive: () => lifecycleController.isActive,
        isViewerReady: () => viewerReady(),
        systemBrightness: () => brightness(),
        onFlowChanged: onFlowChanged,
        onMessage: onMessage,
        onChanged: () {
          if (mounted()) {
            lifecycleController.syncClock(
              showClock: readerController.preferences.showClock,
            );
            onChanged();
          }
        },
      );
  late final EpubReaderAnnotationController annotationController =
      EpubReaderAnnotationController(
        bookId: book['id'] as String,
        library: box,
        engine: readerController.engine,
      );
  late final EpubReaderAnnotationCoordinator annotationCoordinator =
      EpubReaderAnnotationCoordinator(
        annotations: annotationController,
        engine: readerController.engine,
        exportService: annotationExportService,
        bookId: book['id'] as String,
        bookTitle: bookTitle,
        isMounted: mounted,
        onSelectionCleared: clearSelection,
        onMessage: onMessage,
      );
  late final EpubReaderLifecycleController lifecycleController =
      EpubReaderLifecycleController(
        onClockChanged: () {
          if (mounted()) onFooterChanged();
        },
      );
  late final EpubReaderControlsController controlsController =
      EpubReaderControlsController(initiallyVisible: showControlsInitially);
  late final EpubReaderLocationCoordinator locationCoordinator =
      EpubReaderLocationCoordinator(
        isMounted: mounted,
        viewerGeneration: () => viewerGeneration(),
        getCurrentLocation: readerController.engine.getCurrentLocation,
        onRelocated: onRelocated,
        onLocationReady: () => onFooterChanged(),
        onError: debugPrint,
      );
  late final EpubReaderSelectionActionsController selectionActionsController =
      EpubReaderSelectionActionsController(
        selection: () => selection(),
        copy: textSelectionController.copy,
        share: textSelectionController.share,
        lookup: textSelectionController.lookup,
        isMounted: mounted,
        onMessage: onMessage,
      );
  late final EpubReaderAudioController audioController =
      EpubReaderAudioController(
        engine: readerController.engine,
        audio: readerController.audio,
        preferences: () => readerController.preferences,
        isActive: () => mounted() && lifecycleController.isActive,
        onChanged: () {
          if (mounted()) onFooterChanged();
        },
      );
  late final EpubReaderAudioActionsController audioActionsController =
      EpubReaderAudioActionsController(
        availableVoices: audioController.availableVoices,
        setVoice: audioController.setVoice,
        pauseAudio: audioController.pause,
        resumeAudio: audioController.resume,
        isSpeaking: () => audioController.isSpeaking,
        stopAudio: audioController.stop,
        startAudio: audioController.start,
        preferences: () => readerController.preferences,
        updatePreferences: preferencesCoordinator.update,
        chooseVoice: chooseVoice,
        isMounted: mounted,
        onMessage: onMessage,
      );
  late final EpubReaderProfileActionsController profileActionsController =
      EpubReaderProfileActionsController(
        preferences: () => readerController.preferences,
        saveProfile: readerController.saveProfile,
        renameProfile: readerController.renameProfile,
        deleteProfile: readerController.deleteProfile,
        persistAccountDefaults: readerController.saveAccountDefaults,
        loadAccountDefaults: readerController.loadAccountDefaults,
        updatePreferences: preferencesCoordinator.update,
        askName: askName,
        confirmDelete: confirmDelete,
        isMounted: mounted,
        onChanged: () {
          if (mounted()) onChanged();
        },
        onMessage: onMessage,
      );

  late final EpubReaderPreferencesCoordinator preferencesCoordinator =
      EpubReaderPreferencesCoordinator(
        readPreferences: () => readerController.preferences,
        previewDisplay: displayController.previewPreferences,
        updateDisplay: displayController.updatePreferences,
        syncClock: lifecycleController.syncClock,
        isSpeaking: () => audioController.isSpeaking,
        updateSpeechRate: audioController.updateSpeechRate,
        isMounted: mounted,
        isWeb: kIsWeb,
        currentOrientation: () => orientation(),
        applyOrientation: (lock, orientation) => systemController
            .applyOrientation(lock: lock, currentOrientation: orientation),
        resetDisplaySettings: displayController.resetSettings,
        restoreOrientation: systemController.restoreOrientation,
      );

  late final EpubReaderLifecycleCoordinator lifecycleCoordinator =
      EpubReaderLifecycleCoordinator(
        isActive: () => lifecycleController.isActive,
        setActive: lifecycleController.setActive,
        showClock: () => readerController.preferences.showClock,
        setSessionActive: sessionController.setActive,
        syncVolumePageTurning: displayController.syncVolumePageTurning,
        enterImmersiveMode: systemController.enterImmersiveMode,
        applySavedBrightness: displayController.applySavedBrightness,
        flushPosition: readerController.flushPosition,
        stopAudio: stopAudio,
        resetApplicationBrightness:
            displayController.resetApplicationBrightness,
        restoreSystemUi: systemController.restoreSystemUi,
        disposeReader: readerController.dispose,
        clearPlatformHandler: () =>
            _readerPlatformChannel.setMethodCallHandler(null),
        restoreOrientationOnDispose: () =>
            usesPlatformReader &&
            !kIsWeb &&
            readerController.preferences.orientationLock ==
                EpubReaderOrientationLock.current,
        restoreOrientation: systemController.restoreOrientation,
      );

  bool get hasAccountDefaults =>
      box.get(EpubReaderController.accountSettingsKey) is String;

  Future<void> loadSettings(
    VoidCallback ready, {
    Future<bool> Function(Map<String, dynamic>)? acceptRemote,
  }) async {
    await (
      displayController.loadSettings(),
      readerController.prepareInitialPosition(acceptRemote: acceptRemote),
    ).wait;
    if (!mounted()) return;
    lifecycleController.syncClock(
      showClock: readerController.preferences.showClock,
    );
    ready();
    if (usesPlatformReader &&
        !kIsWeb &&
        readerController.preferences.orientationLock ==
            EpubReaderOrientationLock.current) {
      await systemController.applyOrientation(
        lock: EpubReaderOrientationLock.current,
        currentOrientation: orientation(),
      );
    }
  }
}
