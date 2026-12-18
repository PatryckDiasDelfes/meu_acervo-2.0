import '../widgets/settings/epub_classic_settings_bindings.dart';
import '../controllers/reader/epub_classic_reader_session.dart';

import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform, visibleForTesting;
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_reading_activity_coordinator.dart';
import 'package:meu_acervo/features/epub/widgets/dialogs/epub_reader_annotation_dialogs.dart';
import 'package:meu_acervo/features/epub/widgets/dialogs/epub_reader_audio_dialogs.dart';
import 'package:meu_acervo/features/epub/widgets/dialogs/epub_reader_navigation_dialogs.dart';
import 'package:meu_acervo/features/epub/widgets/dialogs/epub_reader_profile_dialogs.dart';
import 'package:meu_acervo/features/epub/services/display/epub_reader_display_settings_factory.dart';
import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_app_bar.dart';

import '../widgets/reader/epub_classic_reader_footer.dart';

import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_error_view.dart';
import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_selection_actions.dart';
import 'package:meu_acervo/features/epub/widgets/settings/epub_reader_settings_sheet.dart';
import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_shell.dart';
import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_viewer.dart';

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
  bool _settingsReady = false;
  EpubDisplaySettings? _initialDisplaySettings;
  bool _viewerReady = false;
  bool _remoteReconciliationStarted = false;
  int _viewerGeneration = 0;
  Widget? _cachedViewer;
  bool _failed = false;
  String? _loadErrorMessage;
  EpubTextSelection? _selectedText;
  final ValueNotifier<EpubLocation?> _locationNotifier = ValueNotifier(null);
  final ValueNotifier<int> _footerRevision = ValueNotifier(0);
  late final EpubReaderAnnotationDialogs _annotationDialogs =
      EpubReaderAnnotationDialogs(
        annotations: _session.annotationController,
        engine: _session.readerController.engine,
      );
  late final _session = EpubClassicReaderSession(
    book: widget.book,
    box: widget.box,
    positionSync: widget.positionSync,
    bookTitle: _title(widget.book),
    usesPlatformReader: widget.readerViewOverride == null,
    showControlsInitially: widget.showControlsInitially,
    supportsAndroid: _supportsAndroidReaderControls,
    mounted: () => mounted,
    readerFailed: () => _failed,
    viewerReady: () => _viewerReady,
    viewerGeneration: () => _viewerGeneration,
    selection: () => _selectedText,
    brightness: () => Theme.of(context).brightness,
    orientation: () => MediaQuery.orientationOf(context),
    onFooterChanged: () {
      if (mounted) _footerRevision.value++;
    },
    onFlowChanged: _rebuildViewerForFlowChange,
    onChanged: () {
      if (mounted) setState(() {});
    },
    stopAudio: _stopReaderAudio,
    clearSelection: () {
      if (mounted) setState(() => _selectedText = null);
    },
    onRelocated: _applyRelocatedLocation,
    onMessage: _readerMessage,
    chooseVoice: (voices, selectedName, selectedLocale) =>
        EpubReaderAudioDialogs.chooseVoice(
          context: context,
          voices: voices,
          selectedName: selectedName,
          selectedLocale: selectedLocale,
        ),
    askName: (initialValue) => EpubReaderProfileDialogs.askName(
      context: context,
      initialValue: initialValue,
      isProfile: true,
    ),
    confirmDelete: (name) =>
        EpubReaderProfileDialogs.confirmDelete(context: context, name: name),
  );

  bool get _supportsAndroidReaderControls =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  EpubDisplaySettings _displaySettingsFor(EpubReaderPreferences preferences) =>
      const EpubReaderDisplaySettingsFactory().create(
        preferences: preferences,
        theme: _buildTheme(),
        isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      );

  void _rebuildViewerForFlowChange() {
    _initialDisplaySettings = _displaySettingsFor(
      _session.readerController.preferences,
    );
    if (!mounted) return;
    setState(() {
      _viewerReady = false;
      _cachedViewer = null;
      _viewerGeneration++;
    });
  }

  Future<void> _loadSettings() => _session.loadSettings(() {
    setState(() {
      _initialDisplaySettings = _displaySettingsFor(
        _session.readerController.preferences,
      );
      _settingsReady = true;
    });
  });

  Color get _backgroundColor =>
      _session.displayController.backgroundColor(Theme.of(context).brightness);

  Color get _foregroundColor =>
      _session.displayController.foregroundColor(Theme.of(context).brightness);

  EpubTheme _buildTheme() =>
      _session.displayController.buildTheme(Theme.of(context).brightness);

  Future<void> _showReadingSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => EpubReaderSettingsSheet(
        bindings: classicSettingsBindings(_session, () => _failed),
      ),
    );
  }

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
    chapters: _session.navigationController.chapters,
    onChapterSelected: _session.navigationController.navigateTo,
    onMessage: _readerMessage,
  );

  Future<void> _searchBook() => EpubReaderNavigationDialogs.searchBook(
    context: context,
    search: _session.navigationController.searchBook,
    onResultSelected: _session.navigationController.navigateTo,
  );

  Future<void> _saveAnnotation({
    required bool underline,
    int color = 0xFFFFE082,
  }) => _session.annotationCoordinator.saveAnnotation(
    selection: _selectedText,
    underline: underline,
    color: color,
  );

  Future<void> _restoreAnnotations() =>
      _session.annotationCoordinator.restoreAnnotations();

  void _readerMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _exportAnnotations() =>
      _session.annotationCoordinator.exportAnnotations();

  Widget _selectionActions() => EpubReaderSelectionMenu(
    onDictionary: () => _session.selectionActionsController.lookupSelectedText(
      translate: false,
    ),
    onTranslate: () =>
        _session.selectionActionsController.lookupSelectedText(translate: true),
    onCopy: _session.selectionActionsController.copySelectedText,
    onShare: _session.selectionActionsController.shareSelectedText,
    onUnderline: () => _saveAnnotation(underline: true),
  );

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted ||
        !_session.readerController.preferences.annotationSelectionMenu) {
      return;
    }
    if (_selectedText == null) {
      _session.controlsController.onSelectionStarted(isWeb: kIsWeb);
    }
    setState(() => _selectedText = selection);
    EpubReaderSelectionFeedback.show(
      context: context,
      isWeb: kIsWeb,
      selectionMenu: _selectionActions(),
      preferredHighlightColor:
          _session.readerController.preferences.highlightColor,
      onHighlight: (color) => _saveAnnotation(underline: false, color: color),
    );
  }

  void _onReaderTouchDown(double x, double y) {
    _session.controlsController.onTouchDown(x, y);
  }

  void _onReaderTouchUp(double x, double y) {
    if (!mounted) return;
    final shouldToggle = _session.controlsController.onTouchUp(
      x,
      y,
      selectionActive: _selectedText != null,
    );
    if (shouldToggle) {
      setState(_session.controlsController.toggle);
    }
  }

  late final EpubReaderReadingActivityCoordinator<EpubLocation>
  _readingActivityCoordinator = EpubReaderReadingActivityCoordinator(
    isMounted: () => mounted,
    isApplyingDisplay: () => _session.displayController.isApplyingDisplay,
    isSpeaking: () => _session.audioController.isSpeaking,
    stopAudio: _session.audioController.stop,
    readProgress: (location) => location.progress,
    onProgressChanged: _session.sessionController.onProgressChanged,
    savePosition: _session.readerController.savePosition,
  );

  void _applyRelocatedLocation(EpubLocation location) {
    if (!mounted) return;
    _locationNotifier.value = location;
    _readingActivityCoordinator.handle(location);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.attachPlatform();
    unawaited(_session.systemController.enterImmersiveMode());
    if (widget.readerViewOverride == null) {
      _session.audioController.initialize();
    }
    unawaited(_loadSettings());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _session.lifecycleCoordinator.handle(state);
  }

  void _stopReaderAudio() {
    if (widget.readerViewOverride != null) return;
    unawaited(_session.audioController.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.lifecycleController.dispose();
    _locationNotifier.dispose();
    _footerRevision.dispose();
    _session.lifecycleCoordinator.dispose();
    super.dispose();
  }

  Widget _readerErrorView() => EpubReaderErrorView(
    foregroundColor: _foregroundColor,
    message:
        _loadErrorMessage ??
        'O arquivo pode estar incompleto ou em um formato não compatível.',
    onRetry: () {
      setState(() {
        _failed = false;
        _loadErrorMessage = null;
        _viewerReady = false;
        _cachedViewer = null;
        _viewerGeneration++;
      });
    },
    onBack: () => Navigator.of(context).maybePop(),
  );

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
          controller: _session.readerController.engine,
          source: _session.readerController.source,
          initialCfi: _locationNotifier.value?.startCfi ?? cfi,
          initialLocations: initialLocations,
          displaySettings: _initialDisplaySettings!,
          onEpubLoaded: () {
            if (!current()) return;
            setState(() => _viewerReady = true);
            unawaited(_restoreAnnotations());
            unawaited(_session.displayController.applyDisplaySettings());
            if (!_remoteReconciliationStarted) {
              _remoteReconciliationStarted = true;
              unawaited(_session.locationCoordinator.reconcileRemotePosition());
            }
          },
          onLocationLoaded: () async {
            if (current()) {
              await _session.locationCoordinator.handleLocationsLoaded();
            }
          },
          onLocationsGenerated: (locations) {
            if (current()) {
              unawaited(_session.readerController.saveLocations(locations));
            }
          },
          onChaptersLoaded: (chapters) {
            if (current()) _session.navigationController.setChapters(chapters);
          },
          onTextSelected: (selection) {
            if (current()) _onTextSelected(selection);
          },
          onDeselection: () {
            if (!current()) return;
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            setState(() {
              _selectedText = null;
              _session.controlsController.onSelectionCleared(isWeb: kIsWeb);
            });
          },
          onFootnoteTapped: (note) {
            if (current()) unawaited(_showFootnote(note));
          },
          onRelocated: (location) {
            if (current()) {
              _session.locationCoordinator.handleRelocated(location);
            }
          },
          onTouchDown: (x, y) {
            if (current()) _onReaderTouchDown(x, y);
          },
          onTouchUp: (x, y) {
            if (current()) _onReaderTouchUp(x, y);
          },
          onLoadError: (error) {
            if (!current()) return;
            setState(() {
              _failed = true;
              _viewerReady = true;
              _session.controlsController.show();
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
    final cfi = _session.readerController.resumableCfi;
    final initialLocations = _session.readerController.cachedLocations;
    final reader = _buildReader(cfi: cfi, initialLocations: initialLocations);

    final page = EpubReaderShell(
      backgroundColor: _backgroundColor,
      appBar: _session.controlsController.isVisible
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
              onCopySelection:
                  _session.selectionActionsController.copySelectedText,
              onAddBookmark: _session.annotationCoordinator.addBookmark,
              onOpenSettings: _showReadingSettings,
            )
          : null,
      reader: reader,
      showRuler:
          _session.readerController.preferences.rulerEnabled &&
          _supportsAndroidReaderControls,
      rulerHeight: _session.readerController.preferences.rulerHeight,
      rulerColor: Color(
        _parseReaderHexColor(
              _session.readerController.preferences.rulerColor,
            ) ??
            0xFFF5D76E,
      ).withValues(alpha: _session.readerController.preferences.rulerOpacity),
      showFooter: _session.controlsController.isVisible,
      footer: EpubClassicReaderFooter(
        session: _session,
        revision: _footerRevision,
        locationNotifier: _locationNotifier,
        backgroundColor: _backgroundColor,
        foregroundColor: _foregroundColor,
        initialProgress: _progress(widget.book),
        failed: _failed,
      ),
    );
    return EpubReaderBackNavigation(child: page);
  }
}
