import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_coordinator.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_audio_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_display_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_session_controller.dart';
import 'package:meu_acervo/features/epub/presentation/dialogs/epub_reader_annotation_dialogs.dart';
import 'package:meu_acervo/features/epub/presentation/dialogs/epub_reader_audio_dialogs.dart';
import 'package:meu_acervo/features/epub/presentation/dialogs/epub_reader_navigation_dialogs.dart';
import 'package:meu_acervo/features/epub/presentation/dialogs/epub_reader_profile_dialogs.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_annotation_export_service.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_display_settings_factory.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_platform_adapter.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_text_selection_service.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_app_bar.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_footer.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_selection_actions.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_settings_sheet.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_shell.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_viewer.dart';

int? _parseReaderHexColor(String value) {
  final normalized = value.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(normalized)) return null;
  return int.tryParse('FF$normalized', radix: 16);
}

double _progress(Map book) {
  final value = (book['progress'] as num?)?.toDouble() ?? 0;
  return value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
}

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;

class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({
    super.key,
    required this.book,
    required this.box,
    this.positionSync,
    this.readerViewOverride,
    @visibleForTesting this.showControlsInitially = false,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;
  final EpubPositionSync? positionSync;

  /// Permite testar os controles sem inicializar o WebView nativo.
  final Widget? readerViewOverride;
  @visibleForTesting
  final bool showControlsInitially;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage>
    with WidgetsBindingObserver {
  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  late final EpubReaderPlatformAdapter _platformAdapter =
      EpubReaderPlatformAdapter(
        channel: _readerPlatformChannel,
        supported:
            widget.readerViewOverride == null &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android,
      );
  final EpubReaderAnnotationExportService _annotationExportService =
      const EpubReaderAnnotationExportService();
  final EpubReaderTextSelectionService _textSelectionService =
      EpubReaderTextSelectionService(channel: _readerPlatformChannel);
  final EpubReaderSessionController _sessionController =
      EpubReaderSessionController();
  late final EpubReaderController _readerController = EpubReaderController(
    book: widget.book,
    library: widget.box,
    positionSync: widget.positionSync,
  );
  late final EpubReaderDisplayController _displayController =
      EpubReaderDisplayController(
        reader: _readerController,
        platform: _platformAdapter,
        isMounted: () => mounted,
        isActive: () => _active,
        isViewerReady: () => _viewerReady,
        systemBrightness: () => Theme.of(context).brightness,
        onFlowChanged: _rebuildViewerForFlowChange,
        onChanged: () {
          if (mounted) {
            _syncClock();
            setState(() {});
          }
        },
      );
  late final EpubReaderAnnotationController _annotationController =
      EpubReaderAnnotationController(
        bookId: widget.book['id'] as String,
        library: widget.box,
        engine: _readerController.engine,
      );
  late final EpubReaderAnnotationCoordinator _annotationCoordinator =
      EpubReaderAnnotationCoordinator(
        annotations: _annotationController,
        engine: _readerController.engine,
        exportService: _annotationExportService,
        bookId: widget.book['id'] as String,
        bookTitle: _title(widget.book),
        isMounted: () => mounted,
        onSelectionCleared: () {
          if (mounted) setState(() => _selectedText = null);
        },
        onMessage: _readerMessage,
      );
  late final EpubReaderAnnotationDialogs _annotationDialogs =
      EpubReaderAnnotationDialogs(
        annotations: _annotationController,
        engine: _readerController.engine,
      );
  bool _settingsReady = false;
  EpubDisplaySettings? _initialDisplaySettings;
  bool _viewerReady = false;
  bool _remoteReconciliationStarted = false;
  int _viewerGeneration = 0;
  Widget? _cachedViewer;
  bool _active = true;
  bool _failed = false;
  String? _loadErrorMessage;
  bool _controlsVisible = false;
  bool _controlsVisibleBeforeSelection = false;
  bool _locationReady = false;
  bool _hasInitialLocation = false;
  int _locationRevision = 0;
  double? _touchStartX;
  double? _touchStartY;
  DateTime? _touchStartedAt;
  final ValueNotifier<EpubLocation?> _locationNotifier = ValueNotifier(null);
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  DateTime _clockNow = DateTime.now();
  final ValueNotifier<int> _footerRevision = ValueNotifier(0);
  Timer? _clockTimer;
  late final EpubReaderAudioController _audioController =
      EpubReaderAudioController(
        engine: _readerController.engine,
        audio: _readerController.audio,
        preferences: () => _readerController.preferences,
        isActive: () => mounted && _active,
        onChanged: () {
          if (mounted) _footerRevision.value++;
        },
      );

  bool get _supportsAndroidReaderControls =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get _fontFamily => _displayController.fontFamily;

  Future<void> _saveReadingProfile() async {
    final name = (await EpubReaderProfileDialogs.askName(
      context: context,
      isProfile: true,
    ))?.trim();
    if (!mounted || name == null || name.isEmpty) return;
    try {
      await _readerController.saveProfile(name, _readerController.preferences);
    } on StateError {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Já existe um perfil com esse nome.')),
        );
      }
    }
  }

  Future<void> _renameReadingProfile(String currentName) async {
    final name = (await EpubReaderProfileDialogs.askName(
      context: context,
      initialValue: currentName,
      isProfile: true,
    ))?.trim();
    if (!mounted || name == null || name.isEmpty || name == currentName) return;
    try {
      await _readerController.renameProfile(currentName, name);
      if (mounted) setState(() {});
    } on StateError {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Já existe um perfil com esse nome.')),
        );
      }
    }
  }

  Future<void> _deleteReadingProfile(String name) async {
    final confirmed = await EpubReaderProfileDialogs.confirmDelete(
      context: context,
      name: name,
    );
    if (confirmed != true || !mounted) return;
    await _readerController.deleteProfile(name);
    if (mounted) setState(() {});
  }

  Future<void> _saveAccountDefaults() async {
    await _readerController.saveAccountDefaults(_readerController.preferences);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Padrão de leitura da conta salvo.')),
      );
    }
  }

  Future<void> _applyAccountDefaults() async {
    final defaults = _readerController.loadAccountDefaults();
    if (defaults == null) return;
    await _updatePreferences(
      _readerController.preferences.withReadingAppearance(defaults),
    );
  }

  EpubDisplaySettings _displaySettingsFor(EpubReaderPreferences preferences) =>
      const EpubReaderDisplaySettingsFactory().create(
        preferences: preferences,
        theme: _buildTheme(),
        isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      );

  void _rebuildViewerForFlowChange() {
    _initialDisplaySettings = _displaySettingsFor(
      _readerController.preferences,
    );
    if (!mounted) return;
    setState(() {
      _viewerReady = false;
      _cachedViewer = null;
      _viewerGeneration++;
    });
  }

  Future<void> _loadSettings() async {
    await _displayController.loadSettings();
    if (!mounted) return;
    _initialDisplaySettings = _displaySettingsFor(
      _readerController.preferences,
    );
    _syncClock();
    setState(() => _settingsReady = true);
    if (widget.readerViewOverride != null ||
        kIsWeb ||
        _readerController.preferences.orientationLock !=
            EpubReaderOrientationLock.current) {
      return;
    }
    final orientation = MediaQuery.orientationOf(context);
    await SystemChrome.setPreferredOrientations(
      orientation == Orientation.portrait
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
  }

  void _previewPreferences(EpubReaderPreferences next) {
    final speechRateChanged =
        next.speechRate != _readerController.preferences.speechRate;
    _displayController.previewPreferences(next);
    if (speechRateChanged && _audioController.isSpeaking) {
      unawaited(_audioController.updateSpeechRate(next.speechRate));
    }
  }

  Future<void> _updatePreferences(EpubReaderPreferences next) async {
    final speechRateChanged =
        next.speechRate != _readerController.preferences.speechRate;
    if (speechRateChanged && _audioController.isSpeaking) {
      unawaited(_audioController.updateSpeechRate(next.speechRate));
    }
    await _displayController.updatePreferences(next);
  }

  Future<void> _syncVolumePageTurning() =>
      _displayController.syncVolumePageTurning();

  Future<void> _applySavedBrightness() =>
      _displayController.applySavedBrightness();

  Future<void> _resetApplicationBrightness() =>
      _displayController.resetApplicationBrightness();

  Future<void> _setApplicationBrightness(double value) async {
    final applied = await _displayController.setApplicationBrightness(value);
    if (!applied && mounted && _supportsAndroidReaderControls) {
      _readerMessage('Não foi possível ajustar o brilho neste aparelho.');
    }
  }

  Future<void> _chooseTtsVoice() async {
    try {
      final voices = await _audioController.availableVoices();
      if (!mounted) return;
      if (voices.isEmpty) {
        _readerMessage('Nenhuma voz TTS foi encontrada no aparelho.');
        return;
      }
      final selected = await EpubReaderAudioDialogs.chooseVoice(
        context: context,
        voices: voices,
        selectedName: _readerController.preferences.ttsVoiceName,
        selectedLocale: _readerController.preferences.ttsVoiceLocale,
      );
      if (selected == null || !mounted) return;
      final name = selected['name'] as String;
      final locale = selected['locale'] as String;
      await _audioController.setVoice(name: name, locale: locale);
      await _updatePreferences(
        _readerController.preferences.copyWith(
          ttsVoiceName: name,
          ttsVoiceLocale: locale,
        ),
      );
    } catch (_) {
      if (mounted) {
        _readerMessage('Não foi possível carregar as vozes deste aparelho.');
      }
    }
  }

  Future<void> _pauseTts() async {
    final paused = await _audioController.pause();
    if (!paused && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A pausa não está disponível nesta versão do motor de voz.',
          ),
        ),
      );
    }
  }

  Future<void> _resumeTts() async {
    final resumed = await _audioController.resume();
    if (!resumed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível retomar a leitura em voz alta.'),
        ),
      );
    }
  }

  Future<void> _startOrStopTts() async {
    if (_audioController.isSpeaking) {
      await _audioController.stop();
      return;
    }
    final error = await _audioController.start();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _handleReaderPlatformCall(MethodCall call) async {
    if (call.method != 'volumeKey' ||
        !_readerController.preferences.volumePageTurning ||
        _readerController.preferences.flow != EpubReaderFlow.paginated ||
        _failed) {
      return;
    }
    if (call.arguments == 'next') {
      _readerController.engine.next();
    } else if (call.arguments == 'previous') {
      _readerController.engine.prev();
    }
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    if (kIsWeb) return;
    final orientation = MediaQuery.orientationOf(context);
    await _updatePreferences(
      _readerController.preferences.copyWith(orientationLock: lock),
    );
    if (!mounted) return;
    if (lock == EpubReaderOrientationLock.system) {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      return;
    }
    await SystemChrome.setPreferredOrientations(
      orientation == Orientation.portrait
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
  }

  Color get _backgroundColor =>
      _displayController.backgroundColor(Theme.of(context).brightness);

  Color get _foregroundColor =>
      _displayController.foregroundColor(Theme.of(context).brightness);

  EpubTheme _buildTheme() =>
      _displayController.buildTheme(Theme.of(context).brightness);

  Future<void> _applyDisplaySettings() =>
      _displayController.applyDisplaySettings();

  Future<void> _resetSettings() async {
    await _displayController.resetSettings();
    if (!kIsWeb) {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
  }

  Future<void> _showReadingSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => EpubReaderSettingsSheet(
        bindings: EpubReaderSettingsBindings(
          readPreferences: () => _readerController.preferences,
          readProfiles: _readerController.readProfiles,
          hasAccountDefaults: () =>
              widget.box.get(EpubReaderController.accountSettingsKey) is String,
          fontFamilies: EpubReaderDisplayController.fontFamilies,
          readFontFamily: () => _fontFamily,
          supportsAndroidReaderControls: _supportsAndroidReaderControls,
          isWeb: kIsWeb,
          readFailed: () => _failed,
          readIsSpeaking: () => _audioController.isSpeaking,
          readIsPaused: () => _audioController.isPaused,
          previewPreferences: _previewPreferences,
          updatePreferences: _updatePreferences,
          saveReadingProfile: _saveReadingProfile,
          renameReadingProfile: _renameReadingProfile,
          deleteReadingProfile: _deleteReadingProfile,
          saveAccountDefaults: _saveAccountDefaults,
          applyAccountDefaults: _applyAccountDefaults,
          setOrientationLock: _setOrientationLock,
          chooseTtsVoice: _chooseTtsVoice,
          pauseTts: _pauseTts,
          resumeTts: _resumeTts,
          startOrStopTts: _startOrStopTts,
          previewApplicationBrightness: (value) {
            _previewPreferences(
              _readerController.preferences.copyWith(
                screenBrightness: value,
                screenBrightnessEnabled: true,
              ),
            );
            unawaited(_platformAdapter.setBrightness(value).then<void>((_) {}));
          },
          setApplicationBrightness: _setApplicationBrightness,
          resetSettings: _resetSettings,
        ),
      ),
    );
  }

  Future<void> _addBookmark() => _annotationCoordinator.addBookmark();

  Future<void> _showBookmarks() => _annotationDialogs.showBookmarks(context);

  Future<void> _showAnnotations() =>
      _annotationDialogs.showAnnotations(context);

  Future<void> _showFootnote(EpubFootnote note) =>
      EpubReaderNavigationDialogs.showFootnote(
        context: context,
        note: note,
        isWeb: kIsWeb,
        onWebMessage: _readerMessage,
      );

  Future<void> _showContents() => EpubReaderNavigationDialogs.showContents(
    context: context,
    chapters: _chapters,
    onChapterSelected: (cfi) => _readerController.engine.display(cfi: cfi),
    onMessage: _readerMessage,
  );

  Future<void> _searchBook() => EpubReaderNavigationDialogs.searchBook(
    context: context,
    search: (query) => _readerController.engine.search(query: query),
    onResultSelected: (cfi) => _readerController.engine.display(cfi: cfi),
  );

  Future<void> _saveAnnotation({
    required bool underline,
    int color = 0xFFFFE082,
  }) => _annotationCoordinator.saveAnnotation(
    selection: _selectedText,
    underline: underline,
    color: color,
  );

  Future<void> _restoreAnnotations() =>
      _annotationCoordinator.restoreAnnotations();

  Future<void> _copySelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    await _textSelectionService.copy(text);
    if (!mounted) return;
    _readerMessage('Trecho copiado para a área de transferência.');
  }

  Future<void> _shareSelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    final result = await _textSelectionService.share(
      text: text,
      title: _title(widget.book),
      isWeb: kIsWeb,
    );
    if (!mounted) return;
    if (result == EpubReaderTextActionResult.copiedFallback) {
      _readerMessage('Compartilhamento nativo indisponível; trecho copiado.');
    }
  }

  void _readerMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _lookupSelectedText({required bool translate}) async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    final result = await _textSelectionService.lookup(
      text: text,
      translate: translate,
    );
    if (!mounted) return;
    switch (result) {
      case EpubReaderTextActionResult.invalidWord:
        _readerMessage('Selecione uma palavra para consultar o dicionário.');
      case EpubReaderTextActionResult.tooLong:
        _readerMessage('Selecione até 1.500 caracteres para traduzir.');
      case EpubReaderTextActionResult.failed:
        _readerMessage('Não foi possível abrir a consulta no navegador.');
      case EpubReaderTextActionResult.opened:
      case EpubReaderTextActionResult.copiedFallback:
        break;
    }
  }

  Future<void> _exportAnnotations() =>
      _annotationCoordinator.exportAnnotations();

  Widget _selectionActions() => EpubReaderSelectionMenu(
    onDictionary: () => _lookupSelectedText(translate: false),
    onTranslate: () => _lookupSelectedText(translate: true),
    onCopy: _copySelectedText,
    onShare: _shareSelectedText,
    onUnderline: () => _saveAnnotation(underline: true),
  );

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted || !_readerController.preferences.annotationSelectionMenu) {
      return;
    }
    if (_selectedText == null) {
      _controlsVisibleBeforeSelection = _controlsVisible;
    }
    setState(() {
      _selectedText = selection;
      if (kIsWeb) _controlsVisible = true;
    });
    EpubReaderSelectionFeedback.show(
      context: context,
      isWeb: kIsWeb,
      selectionMenu: _selectionActions(),
      preferredHighlightColor: _readerController.preferences.highlightColor,
      onHighlight: (color) => _saveAnnotation(underline: false, color: color),
    );
  }

  void _onReaderTouchDown(double x, double y) {
    _touchStartX = x;
    _touchStartY = y;
    _touchStartedAt = DateTime.now();
  }

  void _onReaderTouchUp(double x, double y) {
    final startX = _touchStartX;
    final startY = _touchStartY;
    final startedAt = _touchStartedAt;
    _touchStartX = null;
    _touchStartY = null;
    _touchStartedAt = null;

    if (!mounted ||
        startX == null ||
        startY == null ||
        startedAt == null ||
        _selectedText != null) {
      return;
    }

    final moved = (x - startX).abs() > 0.025 || (y - startY).abs() > 0.025;
    final duration = DateTime.now().difference(startedAt);
    if (moved || duration > const Duration(milliseconds: 350)) return;

    if (x > 0.35 && x < 0.65 && y > 0.2 && y < 0.8) {
      setState(() => _controlsVisible = !_controlsVisible);
    }
  }

  void _onRelocated(EpubLocation location) {
    if (!mounted) return;
    if (_hasInitialLocation) {
      _locationRevision++;
    } else {
      _hasInitialLocation = true;
    }
    _locationNotifier.value = location;

    // A reflow/flow switch can emit relocation events too. Keep the footer
    // synchronized, but do not count a programmatic reposition as reading.
    if (_displayController.isApplyingDisplay) return;

    if (_audioController.isSpeaking) {
      unawaited(_audioController.stop());
    }
    _sessionController.onProgressChanged(location.progress);
    unawaited(_savePosition(location));
  }

  Future<void> _reconcileRemotePosition() async {
    final revision = _locationRevision;
    final initialCfi = widget.book['cfi'] as String?;
    try {
      final resolved = await _readerController.reconcilePosition();
      if (!mounted || resolved == null || revision != _locationRevision) {
        return;
      }
      final remoteCfi = resolved['cfi'];
      if (remoteCfi is String &&
          remoteCfi.isNotEmpty &&
          remoteCfi != initialCfi) {
        _readerController.engine.display(cfi: remoteCfi);
      }
    } catch (error) {
      debugPrint('Não foi possível reconciliar a posição EPUB: $error');
    }
  }

  Future<void> _handleLocationsLoaded() async {
    if (!mounted) return;
    if (!_locationReady) {
      _locationReady = true;
      _footerRevision.value++;
    }
    final generation = _viewerGeneration;

    // Some WebViews finish location generation after the first relocation
    // callback. Read the authoritative position once progress becomes valid.
    final revision = _locationRevision;
    try {
      final location = await _readerController.engine.getCurrentLocation();
      if (!mounted ||
          generation != _viewerGeneration ||
          revision != _locationRevision) {
        return;
      }
      _onRelocated(location);
    } catch (error) {
      debugPrint('Não foi possível atualizar a posição EPUB: $error');
    }
  }

  Future<void> _saveLocations(String locations) =>
      _readerController.saveLocations(locations);

  Future<void> _flushPosition() => _readerController.flushPosition();

  Future<void> _savePosition(EpubLocation location) =>
      _readerController.savePosition(location);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlsVisible = widget.showControlsInitially;
    _readerPlatformChannel.setMethodCallHandler(_handleReaderPlatformCall);
    if (widget.readerViewOverride == null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
    if (widget.readerViewOverride == null) {
      _audioController.initialize();
    }
    unawaited(_loadSettings());
  }

  void _syncClock() {
    if (!_active || !_readerController.preferences.showClock) {
      _clockTimer?.cancel();
      _clockTimer = null;
      return;
    }
    if (_clockTimer != null) return;
    _clockNow = DateTime.now();
    _footerRevision.value++;
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _clockNow = DateTime.now();
      _footerRevision.value++;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_active == (state == AppLifecycleState.resumed)) return;
    _active = state == AppLifecycleState.resumed;
    _syncClock();
    _sessionController.setActive(_active);
    unawaited(_syncVolumePageTurning());
    if (_active) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        unawaited(
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
        );
      }
      unawaited(_applySavedBrightness());
    } else {
      unawaited(_flushPosition());
      _stopReaderAudio();
      unawaited(_resetApplicationBrightness());
    }
  }

  void _stopReaderAudio() {
    if (widget.readerViewOverride != null) return;
    unawaited(_audioController.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _active = false;
    _locationNotifier.dispose();
    _footerRevision.dispose();
    if (widget.readerViewOverride == null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    _clockTimer?.cancel();
    unawaited(_readerController.dispose());
    _stopReaderAudio();
    _readerPlatformChannel.setMethodCallHandler(null);
    unawaited(_syncVolumePageTurning());
    unawaited(_resetApplicationBrightness());
    if (widget.readerViewOverride == null &&
        !kIsWeb &&
        _readerController.preferences.orientationLock ==
            EpubReaderOrientationLock.current) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    super.dispose();
  }

  String get _clockLabel =>
      '${_clockNow.hour.toString().padLeft(2, '0')}:${_clockNow.minute.toString().padLeft(2, '0')}';

  Widget _readerFooter() {
    return ValueListenableBuilder<int>(
      valueListenable: _footerRevision,
      builder: (context, _, _) => ValueListenableBuilder<EpubLocation?>(
        valueListenable: _locationNotifier,
        builder: (context, location, _) => EpubReaderFooter(
          backgroundColor: _backgroundColor,
          foregroundColor: _foregroundColor,
          progress: location?.progress ?? _progress(widget.book),
          progressDisplay: _readerController.preferences.progressDisplay,
          locationReady: _locationReady,
          pageLabel:
              location != null &&
                  location.chapterPage != null &&
                  location.chapterTotalPages != null
              ? 'Página ${location.chapterPage} de ${location.chapterTotalPages} do capítulo'
              : null,
          ttsSpeaking: _audioController.isSpeaking,
          spokenWord: _audioController.spokenWord,
          estimatedRemainingLabel: _sessionController.estimatedRemainingLabel(
            location?.progress,
          ),
          showClock: _readerController.preferences.showClock,
          clockLabel: _clockLabel,
          failed: _failed,
          onPrevious: _readerController.engine.prev,
          onNext: _readerController.engine.next,
        ),
      ),
    );
  }

  Widget _readerErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.menu_book_outlined,
                size: 48,
                color: _foregroundColor.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 16),
              Text(
                'Não foi possível abrir este EPUB',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _foregroundColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _loadErrorMessage ?? 'O arquivo pode estar incompleto ou em um formato não compatível.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _foregroundColor),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _failed = false;
                    _loadErrorMessage = null;
                    _viewerReady = false;
                    _cachedViewer = null;
                    _viewerGeneration++;
                  });
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Voltar à biblioteca'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReader({
    required String? cfi,
    required String? initialLocations,
  }) {
    if (_failed) return _readerErrorView();
    final override = widget.readerViewOverride;
    if (override != null) return override;
    if (!_settingsReady) {
      return const Center(child: CircularProgressIndicator());
    }

    final generation = _viewerGeneration;
    bool current() => mounted && generation == _viewerGeneration;
    return Stack(
      fit: StackFit.expand,
      children: [
        _cachedViewer ??= EpubReaderViewer(
          key: ValueKey(_viewerGeneration),
          controller: _readerController.engine,
          source: _readerController.source,
          initialCfi: _locationNotifier.value?.startCfi ?? cfi,
          initialLocations: initialLocations,
          displaySettings: _initialDisplaySettings!,
          onEpubLoaded: () {
            if (!current()) return;
            setState(() => _viewerReady = true);
            unawaited(_restoreAnnotations());
            unawaited(_applyDisplaySettings());
            if (!_remoteReconciliationStarted) {
              _remoteReconciliationStarted = true;
              unawaited(_reconcileRemotePosition());
            }
          },
          onLocationLoaded: () async {
            if (current()) await _handleLocationsLoaded();
          },
          onLocationsGenerated: (locations) {
            if (current()) unawaited(_saveLocations(locations));
          },
          onChaptersLoaded: (chapters) {
            if (current()) {
              _chapters = chapters;
            }
          },
          onTextSelected: _onTextSelected,
          onDeselection: () {
            if (!current()) return;
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            setState(() {
              _selectedText = null;
              if (kIsWeb && !_controlsVisibleBeforeSelection) {
                _controlsVisible = false;
              }
              _controlsVisibleBeforeSelection = false;
            });
          },
          onFootnoteTapped: _showFootnote,
          onRelocated: (location) {
            if (current()) _onRelocated(location);
          },
          onTouchDown: _onReaderTouchDown,
          onTouchUp: _onReaderTouchUp,
          onLoadError: (error) {
            if (!current()) return;
            setState(() {
              _failed = true;
              _viewerReady = true;
              _controlsVisible = true;
              _loadErrorMessage = error.message.toString();
            });
          },
        ),
        if (!_viewerReady)
          const IgnorePointer(
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // CFI and generated locations are tied to the exact EPUB bytes.
    // A replaced edition must never reopen with stale offsets or locations.
    final cfi = _readerController.resumableCfi;
    final initialLocations = _readerController.cachedLocations;
    final reader = _buildReader(cfi: cfi, initialLocations: initialLocations);

    final page = EpubReaderShell(
      backgroundColor: _backgroundColor,
      appBar: _controlsVisible
          ? EpubReaderAppBar(
              backgroundColor: _backgroundColor,
              foregroundColor: _foregroundColor,
              title: _title(widget.book),
              selectedTextVisible: kIsWeb && _selectedText != null,
              failed: _failed,
              selectionActions: _selectionActions(),
              onToolSelected: (tool) {
                switch (tool) {
                  case 'contents':
                    _showContents();
                  case 'search':
                    _searchBook();
                  case 'bookmarks':
                    _showBookmarks();
                  case 'annotations':
                    _showAnnotations();
                  case 'export-annotations':
                    _exportAnnotations();
                }
              },
              onHighlight: (color) =>
                  _saveAnnotation(underline: false, color: color),
              onUnderline: () => _saveAnnotation(underline: true),
              onCopySelection: _copySelectedText,
              onAddBookmark: _addBookmark,
              onOpenSettings: _showReadingSettings,
            )
          : null,
      reader: reader,
      showRuler:
          _readerController.preferences.rulerEnabled &&
          _supportsAndroidReaderControls,
      rulerHeight: _readerController.preferences.rulerHeight,
      rulerColor: Color(
        _parseReaderHexColor(_readerController.preferences.rulerColor) ??
            0xFFF5D76E,
      ).withValues(alpha: _readerController.preferences.rulerOpacity),
      showFooter: _controlsVisible,
      footer: _readerFooter(),
    );
    if (Router.maybeOf(context) == null) return page;
    return BackButtonListener(
      onBackButtonPressed: () async {
        // Let dialogs, sheets and other routes above the reader handle Back first.
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
          return false;
        }
        final navigator = Navigator.of(context);
        if (!navigator.canPop()) return false;
        navigator.pop();
        return true;
      },
      child: page,
    );
  }
}
