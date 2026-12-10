import 'dart:async';
import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/domain/epub_annotation_export.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_audio_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_controller.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_session_controller.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_platform_adapter.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_theme_resolver.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_footer.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_font_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_layout_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_slider_control.dart';

int? _parseReaderHexColor(String value) {
  final normalized = value.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;


class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({
    super.key,
    required this.book,
    required this.box,
    this.positionSync,
    @visibleForTesting this.readerViewOverride,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;
  final EpubPositionSync? positionSync;

  /// Permite testar os controles sem inicializar o WebView nativo.
  @visibleForTesting
  final Widget? readerViewOverride;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage>
    with WidgetsBindingObserver {
  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  final EpubReaderPlatformAdapter _platformAdapter =
      EpubReaderPlatformAdapter(channel: _readerPlatformChannel);
  final EpubReaderSessionController _sessionController =
      EpubReaderSessionController();
  late final EpubReaderController _readerController = EpubReaderController(
    book: widget.book,
    library: widget.box,
    positionSync: widget.positionSync,
  );
  late final EpubReaderAnnotationController _annotationController =
      EpubReaderAnnotationController(
        bookId: widget.book['id'] as String,
        library: widget.box,
        engine: _readerController.engine,
      );
  bool _viewerReady = false;
  bool _active = true;
  bool _applyingDisplay = false;
  bool _displayPending = false;
  bool _failed = false;
  bool _controlsVisible = true;
  bool _settingsLoaded = false;
  bool _locationReady = false;
  EpubLocation? _currentLocation;
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  int _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 0.8;
  double _pageMargin = 8;
  double _verticalPageMargin = 12;
  double _screenBrightness = 0.5;
  late final EpubReaderAudioController _audioController =
      EpubReaderAudioController(
        engine: _readerController.engine,
        audio: _readerController.audio,
        preferences: () => _readerController.preferences,
        isActive: () => mounted && _active,
        onChanged: () {
          if (mounted) setState(() {});
        },
      );
  String _fontFamily = 'Georgia';
  String _readingTheme = 'light';
  String _alignment = 'left';

  bool get _supportsAndroidReaderControls =>
      _platformAdapter.supportsReaderControls;

  static const _fontFamilies = <String, String>{
    'Georgia': 'Georgia, serif',
    'Literata': 'Literata, Georgia, serif',
    'Palatino': 'Palatino, "Palatino Linotype", serif',
    'Times New Roman': '"Times New Roman", serif',
    'Arial': 'Arial, sans-serif',
    'Verdana': 'Verdana, sans-serif',
    'Roboto': 'Roboto, Arial, sans-serif',
    'Monospace': 'monospace',
  };

  Future<void> _saveReadingProfile() async {
    final name = (await _askThemeName(isProfile: true))?.trim();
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
    final name = (await _askThemeName(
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir perfil?'),
        content: Text('O perfil "$name" será removido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _readerController.deleteProfile(name);
    if (mounted) setState(() {});
  }

  Future<void> _applyReadingProfile(EpubReaderPreferences appearance) =>
      _updatePreferences(_readerController.preferences.withReadingAppearance(appearance));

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

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    _readerController.preferences = await _readerController.loadPreferences();
    if (!mounted) return;
    _fontSize = _readerController.preferences.fontSize.clamp(14, 40).toInt();
    _lineHeight = _readerController.preferences.lineHeight.clamp(1.0, 2.5).toDouble();
    _paragraphSpacing = _readerController.preferences.paragraphSpacing.clamp(0, 3).toDouble();
    _pageMargin = _readerController.preferences.pageMargin.clamp(0, 40).toDouble();
    _verticalPageMargin = _readerController.preferences.verticalPageMargin
        .clamp(0, 32)
        .toDouble();
    _fontFamily = _fontFamilies.containsKey(_readerController.preferences.fontFamily)
        ? _readerController.preferences.fontFamily
        : 'Georgia';
    _readingTheme = _readerController.preferences.theme.name;
    _alignment = _readerController.preferences.alignment.name;
    _settingsLoaded = true;
    _screenBrightness = _readerController.preferences.screenBrightness;
    setState(() {});
    unawaited(_applyDisplaySettings());
    await _syncVolumePageTurning();
    await _applySavedBrightness();
    if (!kIsWeb &&
        _readerController.preferences.orientationLock == EpubReaderOrientationLock.current &&
        mounted) {
      final orientation = MediaQuery.orientationOf(context);
      await SystemChrome.setPreferredOrientations(
        orientation == Orientation.portrait
            ? [DeviceOrientation.portraitUp]
            : [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ],
      );
    }
  }

  Future<void> _persistSettings() async {
    _readerController.preferences = _readerController.preferences.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      pageMargin: _pageMargin,
      verticalPageMargin: _verticalPageMargin,
      fontFamily: _fontFamily,
      theme: EpubReaderTheme.values.byName(_readingTheme),
      alignment: EpubReaderAlignment.values.byName(_alignment),
    );
    await _readerController.persistPreferences(_readerController.preferences);
  }

  Future<void> _updatePreferences(EpubReaderPreferences next) async {
    if (!mounted) return;
    setState(() {
      _readerController.preferences = next;
      _screenBrightness = next.screenBrightness;
      _fontSize = next.fontSize.clamp(14, 40).toInt();
      _lineHeight = next.lineHeight;
      _paragraphSpacing = next.paragraphSpacing;
      _pageMargin = next.pageMargin;
      _verticalPageMargin = next.verticalPageMargin;
      _fontFamily = _fontFamilies.containsKey(next.fontFamily)
          ? next.fontFamily
          : 'Georgia';
      _readingTheme = next.theme.name;
      _alignment = next.alignment.name;
    });
    unawaited(_applyDisplaySettings());
    await _persistSettings();
    await _syncVolumePageTurning();
  }

  Future<void> _syncVolumePageTurning() =>
      _platformAdapter.syncVolumePageTurning(
        enabled: mounted &&
            _active &&
            _readerController.preferences.volumePageTurning &&
            _readerController.preferences.flow == EpubReaderFlow.paginated,
      );

  Future<void> _applySavedBrightness() async {
    if (!mounted) return;
    await _platformAdapter.applySavedBrightness(
      active: _active,
      enabled: _readerController.preferences.screenBrightnessEnabled,
      brightness: _readerController.preferences.screenBrightness,
    );
  }

  Future<void> _resetApplicationBrightness() =>
      _platformAdapter.resetBrightness();

  Future<void> _setApplicationBrightness(double value) async {
    final applied = await _platformAdapter.setBrightness(value);
    if (applied && mounted) {
      await _updatePreferences(
        _readerController.preferences.copyWith(
          screenBrightness: value,
          screenBrightnessEnabled: true,
        ),
      );
      return;
    }
    if (!applied && mounted && _supportsAndroidReaderControls) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível ajustar o brilho neste aparelho.'),
        ),
      );
    }
  }

  Future<void> _chooseTtsVoice() async {
    try {
      final voices = await _audioController.availableVoices();
      if (!mounted) return;
      if (voices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nenhuma voz TTS foi encontrada no aparelho.'),
          ),
        );
        return;
      }
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Voz da leitura'),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: ListView.builder(
              itemCount: voices.length,
              itemBuilder: (_, index) {
                final voice = voices[index];
                final name = voice['name'] as String;
                final locale = voice['locale'] as String;
                final active =
                    name == _readerController.preferences.ttsVoiceName &&
                    locale == _readerController.preferences.ttsVoiceLocale;
                return ListTile(
                  title: Text(name),
                  subtitle: Text(locale),
                  trailing: active ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(dialogContext, voice),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
          ],
        ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar as vozes deste aparelho.'),
          ),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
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

  Future<void> _applyPreset(EpubReaderPreset preset) =>
      _updatePreferences(_readerController.preferences.applyPreset(preset));

  Future<void> _setFlow(EpubReaderFlow flow) async {
    await _updatePreferences(_readerController.preferences.copyWith(flow: flow));
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    if (kIsWeb) return;
    final orientation = MediaQuery.orientationOf(context);
    await _updatePreferences(_readerController.preferences.copyWith(orientationLock: lock));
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

  final EpubReaderThemeResolver _themeResolver =
      const EpubReaderThemeResolver();

  Color get _backgroundColor => _themeResolver.backgroundColor(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
      );

  Color get _foregroundColor => _themeResolver.foregroundColor(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
      );

  EpubTheme _buildTheme() => _themeResolver.build(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
        fontFamilies: _fontFamilies,
      );

  Future<void> _applyDisplaySettings() async {
    if (!_settingsLoaded || !_viewerReady || !mounted) return;
    _displayPending = true;
    if (_applyingDisplay) return;

    _applyingDisplay = true;
    final anchor = _currentLocation?.startCfi ?? widget.book['cfi'] as String?;
    try {
      while (_displayPending && mounted) {
        _displayPending = false;
        final flow = _readerController.preferences.flow == EpubReaderFlow.scrolled
            ? EpubFlow.scrolled
            : EpubFlow.paginated;
        final size = _fontSize.toDouble();
        final theme = _buildTheme();
        await _readerController.engine.setFlow(flow: flow);
        if (!mounted) return;
        await _readerController.engine.setFontSize(fontSize: size);
        if (!mounted) return;
        await _readerController.engine.updateTheme(theme: theme);
      }
      if (mounted && anchor != null && anchor.isNotEmpty) {
        _readerController.engine.display(cfi: anchor);
      }
    } catch (error, stack) {
      debugPrint('Falha ao aplicar ajustes do EPUB: $error\n$stack');
    } finally {
      _applyingDisplay = false;
    }
  }

  Future<void> _resetSettings() async {
    await _resetApplicationBrightness();
    await _updatePreferences(
      const EpubReaderPreferences().copyWith(
        customThemes: _readerController.preferences.customThemes,
      ),
    );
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
      builder: (sheetContext) => DefaultTabController(
        length: 4,
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> update(Future<void> Function() action) async {
              await action();
              if (sheetContext.mounted) setSheetState(() {});
            }

            Widget fontTab() => EpubReaderFontSettingsTab(
              fontFamilies: _fontFamilies,
              selectedFontFamily: _fontFamily,
              fontSize: _fontSize,
              lineHeight: _lineHeight,
              paragraphSpacing: _paragraphSpacing,
              backgroundColor: _backgroundColor,
              foregroundColor: _foregroundColor,
              onFontFamilyChanged: (name) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    fontFamily: name,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onFontSizeChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    fontSize: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onLineHeightChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    lineHeight: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onParagraphSpacingChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    paragraphSpacing: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
            );

            Widget layoutTab() => EpubReaderLayoutSettingsTab(
              readingTheme: _readingTheme,
              useSystemTheme: _readerController.preferences.useSystemTheme,
              respectPublisherStyles:
                  _readerController.preferences.respectPublisherStyles,
              flow: _readerController.preferences.flow,
              pageMargin: _pageMargin,
              verticalPageMargin: _verticalPageMargin,
              alignment: _readerController.preferences.alignment,
              orientationLock: _readerController.preferences.orientationLock,
              isWeb: kIsWeb,
              onThemeChanged: (value) => update(() async {
                setState(() => _readingTheme = value);
                if (value == 'light') unawaited(_applyDisplaySettings());
                await _persistSettings();
                if (mounted) setState(() {});
              }),
              onUseSystemThemeChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(useSystemTheme: value),
                ),
              ),
              onRespectPublisherStylesChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    respectPublisherStyles: value,
                  ),
                ),
              ),
              onFlowChanged: (value) => update(() => _setFlow(value)),
              onPageMarginChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    pageMargin: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onVerticalPageMarginChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    verticalPageMargin: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onAlignmentChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    alignment: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onOrientationLockChanged: (value) =>
                  update(() => _setOrientationLock(value)),
            );

            Widget themesTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Temas predefinidos'),
                for (final item in [
                  (
                    EpubReaderPreset.compact,
                    'Compacto',
                    'Texto menor e leitura mais densa',
                  ),
                  (
                    EpubReaderPreset.standard,
                    'Padrão',
                    'Equilíbrio entre tamanho e espaçamento',
                  ),
                  (
                    EpubReaderPreset.large,
                    'Grande',
                    'Texto maior e mais espaçado',
                  ),
                  (
                    EpubReaderPreset.lowVision,
                    'Baixa visão',
                    'Fonte ampliada e contraste escuro',
                  ),
                ])
                  Card(
                    child: ListTile(
                      leading: Icon(
                        _readerController.preferences.preset == item.$1
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                      ),
                      title: Text(item.$2),
                      subtitle: Text(item.$3),
                      onTap: () => update(() => _applyPreset(item.$1)),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    final name = await _askThemeName();
                    if (name == null || name.trim().isEmpty) return;
                    if (_hasDuplicateThemeName(name)) {
                      _showThemeNameConflict();
                      return;
                    }
                    final theme = EpubReaderCustomTheme(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: name.trim(),
                      preferences: _readerController.preferences.copyWith(
                        customThemes: const [],
                      ),
                    );
                    await update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(
                          customThemes: [..._readerController.preferences.customThemes, theme],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Salvar configuração como tema'),
                ),
                if (_readerController.preferences.customThemes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Meus temas'),
                  for (final theme in _readerController.preferences.customThemes)
                    Card(
                      child: ListTile(
                        title: Text(theme.name),
                        subtitle: Text(
                          '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
                        ),
                        onTap: () => update(
                          () => _updatePreferences(
                            theme.preferences.copyWith(
                              customThemes: _readerController.preferences.customThemes,
                            ),
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'rename') {
                              final name = await _askThemeName(
                                initialValue: theme.name,
                              );
                              if (name == null || name.trim().isEmpty) return;
                              if (_hasDuplicateThemeName(
                                name,
                                excludingId: theme.id,
                              )) {
                                _showThemeNameConflict();
                                return;
                              }
                              final items = _readerController.preferences.customThemes
                                  .map(
                                    (t) => t.id == theme.id
                                        ? EpubReaderCustomTheme(
                                            id: t.id,
                                            name: name.trim(),
                                            preferences: t.preferences,
                                          )
                                        : t,
                                  )
                                  .toList();
                              await update(
                                () => _updatePreferences(
                                  _readerController.preferences.copyWith(customThemes: items),
                                ),
                              );
                            } else if (action == 'delete') {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Excluir tema?'),
                                  content: Text(
                                    'O tema "${theme.name}" será removido.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, true),
                                      child: const Text('Excluir'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !mounted) return;
                              await update(
                                () => _updatePreferences(
                                  _readerController.preferences.copyWith(
                                    customThemes: _readerController.preferences.customThemes
                                        .where((t) => t.id != theme.id)
                                        .toList(),
                                  ),
                                ),
                              );
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text('Renomear'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Excluir'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                const Text('Perfis de leitura'),
                for (final (name, appearance) in [
                  (
                    'Leitura noturna',
                    const EpubReaderPreferences(theme: EpubReaderTheme.dark),
                  ),
                  (
                    'Texto ampliado',
                    EpubReaderPreferences.presetFor(EpubReaderPreset.large),
                  ),
                  (
                    'Leitura rápida',
                    EpubReaderPreferences.presetFor(EpubReaderPreset.compact),
                  ),
                ])
                  ListTile(
                    leading: const Icon(Icons.book_outlined),
                    title: Text(name),
                    onTap: () => update(() => _applyReadingProfile(appearance)),
                  ),
                for (final entry in _readerController.readProfiles().entries)
                  ListTile(
                    leading: const Icon(Icons.bookmark_outline),
                    title: Text(entry.key),
                    onTap: () => update(
                      () => _applyReadingProfile(
                        EpubReaderPreferences.decode(entry.value),
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Opções do perfil ${entry.key}',
                      onSelected: (action) async {
                        if (action == 'rename') {
                          await update(() => _renameReadingProfile(entry.key));
                        } else if (action == 'delete') {
                          await update(() => _deleteReadingProfile(entry.key));
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Renomear')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('Salvar ajustes como perfil'),
                  onTap: () => update(_saveReadingProfile),
                ),
              ],
            );

            Widget moreTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Preferências de leitura'),
                  subtitle: Text(
                    'Os ajustes são salvos neste livro. O padrão da conta é usado em livros sem ajustes próprios.',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.save_outlined),
                  title: const Text('Salvar como padrão da conta'),
                  onTap: () => update(_saveAccountDefaults),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_backup_restore),
                  title: const Text('Aplicar padrão da conta neste livro'),
                  enabled: widget.box.get(EpubReaderController.accountSettingsKey) is String,
                  onTap: () => update(_applyAccountDefaults),
                ),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Régua de leitura'),
                  subtitle: const Text(
                    'Sobreposição visual disponível apenas no Android nesta versão.',
                  ),
                  value:
                      _readerController.preferences.rulerEnabled &&
                      _supportsAndroidReaderControls,
                  onChanged: !_supportsAndroidReaderControls
                      ? null
                      : (v) => update(
                          () => _updatePreferences(
                            _readerController.preferences.copyWith(rulerEnabled: v),
                          ),
                        ),
                ),
                if (_supportsAndroidReaderControls &&
                    _readerController.preferences.rulerEnabled) ...[
                  const SizedBox(height: 8),
                  const Text('Cor da régua'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in const [
                        ('Amarelo', '#F5D76E'),
                        ('Verde', '#A5D6A7'),
                        ('Azul', '#90CAF9'),
                        ('Rosa', '#F48FB1'),
                      ])
                        ChoiceChip(
                          label: Text(option.$1),
                          selected: _readerController.preferences.rulerColor == option.$2,
                          onSelected: (_) => update(
                            () => _updatePreferences(
                              _readerController.preferences.copyWith(rulerColor: option.$2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  EpubReaderSliderControl(
                    label: 'Opacidade da régua',
                    value: '${(_readerController.preferences.rulerOpacity * 100).round()}%',
                    current: _readerController.preferences.rulerOpacity,
                    min: 0.05,
                    max: 0.8,
                    divisions: 15,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(rulerOpacity: v),
                      ),
                    ),
                  ),
                  EpubReaderSliderControl(
                    label: 'Altura da régua',
                    value: '${_readerController.preferences.rulerHeight.round()} px',
                    current: _readerController.preferences.rulerHeight,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(rulerHeight: v),
                      ),
                    ),
                  ),
                ],
                const Divider(),
                const Text('Progresso da leitura'),
                SegmentedButton<EpubReaderProgressDisplay>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.location,
                      icon: Icon(Icons.percent),
                      label: Text('Localização'),
                    ),
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.timeRemaining,
                      icon: Icon(Icons.schedule),
                      label: Text('Tempo restante'),
                    ),
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.hidden,
                      icon: Icon(Icons.visibility_off),
                      label: Text('Ocultar'),
                    ),
                  ],
                  selected: {_readerController.preferences.progressDisplay},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(progressDisplay: v.first),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar relógio'),
                  value: _readerController.preferences.showClock,
                  onChanged: (v) => update(
                    () =>
                        _updatePreferences(_readerController.preferences.copyWith(showClock: v)),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ações ao selecionar texto'),
                  value: _readerController.preferences.annotationSelectionMenu,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(annotationSelectionMenu: v),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Leitura em voz alta'),
                  subtitle: const Text(
                    'Lê a página atual, permite pausar/continuar e acompanha a palavra falada no indicador. Avance para outra página e inicie novamente.',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_audioController.isSpeaking)
                        IconButton.filledTonal(
                          tooltip: _audioController.isPaused
                              ? 'Continuar leitura'
                              : 'Pausar leitura',
                          onPressed: _failed
                              ? null
                              : _audioController.isPaused
                              ? _resumeTts
                              : _pauseTts,
                          icon: Icon(
                            _audioController.isPaused ? Icons.play_arrow : Icons.pause,
                          ),
                        ),
                      IconButton.filledTonal(
                        tooltip: _audioController.isSpeaking
                            ? 'Parar leitura'
                            : 'Ler página atual',
                        onPressed: _failed ? null : _startOrStopTts,
                        icon: Icon(
                          _audioController.isSpeaking ? Icons.stop : Icons.play_arrow,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Velocidade da leitura em voz alta'),
                  subtitle: Text(
                    '${(_readerController.preferences.speechRate * 100).round()}% da escala do motor de voz',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Voz utilizada'),
                  subtitle: Text(
                    _readerController.preferences.ttsVoiceName == null
                        ? 'Voz padrão do aparelho'
                        : '${_readerController.preferences.ttsVoiceName} · ${_readerController.preferences.ttsVoiceLocale ?? ''}',
                  ),
                  trailing: const Icon(Icons.record_voice_over_outlined),
                  onTap: _chooseTtsVoice,
                ),
                Slider(
                  value: _readerController.preferences.speechRate.clamp(0.25, 1.0),
                  min: 0.25,
                  max: 1.0,
                  divisions: 15,
                  label: '${(_readerController.preferences.speechRate * 100).round()}%',
                  onChanged: (value) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(speechRate: value),
                    ),
                  ),
                ),
                if (_supportsAndroidReaderControls)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.volume_up_outlined),
                    title: const Text('Botões de volume viram páginas'),
                    subtitle: Text(
                      _readerController.preferences.flow == EpubReaderFlow.paginated
                          ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                          : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
                    ),
                    value: _readerController.preferences.volumePageTurning,
                    onChanged: _readerController.preferences.flow != EpubReaderFlow.paginated
                        ? null
                        : (enabled) => update(
                            () => _updatePreferences(
                              _readerController.preferences.copyWith(volumePageTurning: enabled),
                            ),
                          ),
                  ),
                if (_supportsAndroidReaderControls) ...[
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.brightness_6_outlined),
                    title: const Text('Brilho durante a leitura'),
                    subtitle: const Text(
                      'Ajusta somente a janela do aplicativo. O brilho original é restaurado ao fechar o leitor.',
                    ),
                    trailing: Text('${(_screenBrightness * 100).round()}%'),
                  ),
                  Slider(
                    value: _screenBrightness.clamp(0.0, 1.0),
                    min: 0,
                    max: 1,
                    divisions: 20,
                    label: '${(_screenBrightness * 100).round()}%',
                    onChanged: (value) =>
                        update(() => _setApplicationBrightness(value)),
                  ),
                ],
                if (_supportsAndroidReaderControls)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.auto_awesome_motion_outlined),
                    title: const Text('Animação de encaixe Android'),
                    subtitle: const Text(
                      'Usa a animação nativa de snap da engine. Experimental: a engine documenta possível falha no callback de progresso enquanto a animação está ativa.',
                    ),
                    value: _readerController.preferences.pageAnimation,
                    onChanged: (enabled) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(pageAnimation: enabled),
                      ),
                    ),
                  ),
              ],
            );

            return SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Personalizar leitura',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => update(_resetSettings),
                          child: const Text('Restaurar'),
                        ),
                      ],
                    ),
                  ),
                  const TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'Fonte'),
                      Tab(text: 'Layout'),
                      Tab(text: 'Temas'),
                      Tab(text: 'Mais'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        fontTab(),
                        layoutTab(),
                        themesTab(),
                        moreTab(),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  bool _hasDuplicateThemeName(String name, {String? excludingId}) {
    final normalized = name.trim().toLowerCase();
    return _readerController.preferences.customThemes.any(
      (theme) =>
          theme.id != excludingId &&
          theme.name.trim().toLowerCase() == normalized,
    );
  }

  void _showThemeNameConflict() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Já existe um tema com esse nome.')),
    );
  }

  Future<String?> _askThemeName({
    String initialValue = '',
    bool isProfile = false,
  }) async {
    var name = initialValue;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isProfile
              ? initialValue.isEmpty
                    ? 'Novo perfil de leitura'
                    : 'Renomear perfil de leitura'
              : initialValue.isEmpty
              ? 'Novo tema'
              : 'Renomear tema',
        ),
        content: TextFormField(
          initialValue: initialValue,
          onChanged: (value) => name = value,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            labelText: isProfile ? 'Nome do perfil' : 'Nome do tema',
          ),
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, name),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }


  Future<void> _addBookmark() async {
    try {
      final location = await _readerController.engine.getCurrentLocation();
      final saved = await _annotationController.addBookmark(location);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Marcador salvo.' : 'Esta posição já está marcada.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar o marcador.')),
        );
      }
    }
  }

  Future<void> _showBookmarks() async {
    final bookmarks = _annotationController.readBookmarks();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.55,
          child: Column(
            children: [
              const ListTile(
                title: Text(
                  'Marcadores',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: bookmarks.isEmpty
                    ? const Center(
                        child: Text('Você ainda não salvou marcadores.'),
                      )
                    : ListView.builder(
                        itemCount: bookmarks.length,
                        itemBuilder: (_, index) {
                          final item = bookmarks[index];
                          final progress =
                              ((item['progress'] as num?)?.toDouble() ?? 0)
                                  .clamp(0.0, 1.0);
                          return ListTile(
                            leading: const Icon(Icons.bookmark_outline),
                            title: Text('Posição ${(progress * 100).round()}%'),
                            subtitle: Text(item['createdAt'] as String? ?? ''),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _readerController.engine.display(cfi: item['cfi'] as String);
                            },
                            trailing: IconButton(
                              tooltip: 'Excluir marcador',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await _annotationController.deleteBookmark(
                                  item['cfi'] as String,
                                );
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                await _showBookmarks();
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _editAnnotationNote(Map<String, dynamic> annotation) async {
    final controller = TextEditingController(
      text: annotation['note'] as String? ?? '',
    );
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nota da anotação'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'Escreva uma observação sobre este trecho…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Salvar nota'),
          ),
        ],
      ),
    );
    if (shouldSave != true) {
      controller.dispose();
      return false;
    }

    final cfi = annotation['cfi'];
    if (cfi is String && cfi.isNotEmpty) {
      await _annotationController.updateAnnotationNote(
        cfi: cfi,
        note: controller.text.trim(),
      );
      annotation['note'] = controller.text.trim();
    }
    controller.dispose();
    return true;
  }

  Future<void> _showAnnotations() async {
    final annotations = _annotationController.readAnnotations();
    final searchController = TextEditingController();
    var typeFilter = 'all';
    var sortOrder = 'recent';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final query = searchController.text.trim().toLowerCase();
          final visible = annotations.where((item) {
            final type = item['type'] == 'underline'
                ? 'underline'
                : 'highlight';
            final matchesType = typeFilter == 'all' || type == typeFilter;
            final searchable = '${item['text'] ?? ''} ${item['note'] ?? ''}'
                .toLowerCase();
            return matchesType && (query.isEmpty || searchable.contains(query));
          }).toList();
          visible.sort((left, right) {
            if (sortOrder == 'alphabetical') {
              return (left['text'] as String? ?? '').toLowerCase().compareTo(
                (right['text'] as String? ?? '').toLowerCase(),
              );
            }
            final leftDate = DateTime.tryParse(
              left['createdAt'] as String? ?? '',
            );
            final rightDate = DateTime.tryParse(
              right['createdAt'] as String? ?? '',
            );
            final comparison =
                (leftDate ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
                  rightDate ?? DateTime.fromMillisecondsSinceEpoch(0),
                );
            return sortOrder == 'oldest' ? comparison : -comparison;
          });

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.78,
              child: Column(
                children: [
                  const ListTile(
                    title: Text(
                      'Anotações e destaques',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Pesquise, filtre e organize os trechos salvos neste livro.',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Buscar no trecho ou na nota',
                        suffixIcon: searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpar busca',
                                onPressed: () {
                                  searchController.clear();
                                  setSheetState(() {});
                                },
                                icon: const Icon(Icons.close),
                              ),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('Todas'),
                                  selected: typeFilter == 'all',
                                  onSelected: (_) =>
                                      setSheetState(() => typeFilter = 'all'),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: const Text('Destaques'),
                                  selected: typeFilter == 'highlight',
                                  onSelected: (_) => setSheetState(
                                    () => typeFilter = 'highlight',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: const Text('Sublinhados'),
                                  selected: typeFilter == 'underline',
                                  onSelected: (_) => setSheetState(
                                    () => typeFilter = 'underline',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Ordenar anotações',
                          initialValue: sortOrder,
                          onSelected: (value) =>
                              setSheetState(() => sortOrder = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'recent',
                              child: Text('Mais recentes'),
                            ),
                            PopupMenuItem(
                              value: 'oldest',
                              child: Text('Mais antigas'),
                            ),
                            PopupMenuItem(
                              value: 'alphabetical',
                              child: Text('Ordem alfabética'),
                            ),
                          ],
                          icon: const Icon(Icons.sort),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${visible.length} de ${annotations.length} anotações',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  Expanded(
                    child: annotations.isEmpty
                        ? const Center(
                            child: Text('Você ainda não salvou anotações.'),
                          )
                        : visible.isEmpty
                        ? const Center(
                            child: Text(
                              'Nenhuma anotação corresponde à busca.',
                            ),
                          )
                        : ListView.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              final cfi = item['cfi'] as String? ?? '';
                              final isUnderline = item['type'] == 'underline';
                              final selectedText =
                                  (item['text'] as String? ?? '').trim();
                              return ListTile(
                                leading: Icon(
                                  isUnderline
                                      ? Icons.format_underlined
                                      : Icons.highlight,
                                ),
                                title: Text(
                                  selectedText.isEmpty
                                      ? 'Trecho sem texto salvo'
                                      : selectedText,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  [
                                        isUnderline ? 'Sublinhado' : 'Destaque',
                                        (item['note'] as String? ?? '').trim(),
                                      ]
                                      .where((value) => value.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: cfi.isEmpty
                                    ? null
                                    : () {
                                        Navigator.pop(sheetContext);
                                        _readerController.engine.display(cfi: cfi);
                                      },
                                trailing: Wrap(
                                  spacing: 0,
                                  children: [
                                    IconButton(
                                      tooltip: 'Editar nota',
                                      icon: const Icon(Icons.edit_note),
                                      onPressed: () async {
                                        final changed =
                                            await _editAnnotationNote(item);
                                        if (changed && sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Excluir anotação',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () async {
                                        if (cfi.isNotEmpty) {
                                          await _annotationController
                                              .deleteAnnotation(
                                                cfi,
                                                underline: isUnderline,
                                              );
                                        }
                                        annotations.removeWhere(
                                          (entry) => entry['cfi'] == cfi,
                                        );
                                        if (sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchController.dispose();
  }

  Future<void> _showFootnote(EpubFootnote note) async {
    final content = note.text.trim();
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            content.isEmpty ? 'Nota de rodapé sem texto extraído.' : content,
          ),
          duration: const Duration(seconds: 12),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nota de rodapé',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  content.isEmpty
                      ? 'Esta nota não possui texto extraído.'
                      : content,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showContents() async {
    if (_chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O sumário ainda não foi carregado.')),
      );
      return;
    }
    Widget chapterTile(EpubChapter chapter, int depth) => Padding(
      padding: EdgeInsets.only(left: depth * 16.0),
      child: Column(
        children: [
          ListTile(
            dense: true,
            title: Text(
              chapter.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () {
              Navigator.pop(context);
              _readerController.engine.display(cfi: chapter.href);
            },
          ),
          for (final child in chapter.subitems) chapterTile(child, depth + 1),
        ],
      ),
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ListView(
            children: [
              const ListTile(
                title: Text(
                  'Sumário',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final chapter in _chapters) chapterTile(chapter, 0),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _searchBook() async {
    final queryController = TextEditingController();
    List<EpubSearchResult> results = [];
    bool searching = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Buscar no livro'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: queryController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Digite uma palavra ou frase',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: searching
                          ? null
                          : () async {
                              final query = queryController.text.trim();
                              if (query.isEmpty) return;
                              setDialogState(() {
                                searching = true;
                                error = null;
                              });
                              try {
                                final found = await _readerController.engine
                                    .search(query: query)
                                    .timeout(const Duration(seconds: 20));
                                setDialogState(() => results = found);
                              } catch (_) {
                                setDialogState(
                                  () => error = 'A busca demorou demais ou não pôde ser concluída.',
                                );
                              } finally {
                                setDialogState(() => searching = false);
                              }
                            },
                    ),
                  ),
                  onSubmitted: (_) async {
                    final query = queryController.text.trim();
                    if (query.isEmpty || searching) return;
                    setDialogState(() {
                      searching = true;
                      error = null;
                    });
                    try {
                      final found = await _readerController.engine
                          .search(query: query)
                          .timeout(const Duration(seconds: 20));
                      setDialogState(() => results = found);
                    } catch (_) {
                      setDialogState(
                        () => error =
                            'A busca demorou demais ou não pôde ser concluída.',
                      );
                    } finally {
                      setDialogState(() => searching = false);
                    }
                  },
                ),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!searching && results.isNotEmpty)
                  SizedBox(
                    height: 280,
                    child: ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, index) => ListTile(
                        title: Text(
                          results[index].excerpt,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          Navigator.pop(dialogContext);
                          _readerController.engine.display(cfi: results[index].cfi);
                        },
                      ),
                    ),
                  ),
                if (!searching &&
                    results.isEmpty &&
                    error == null &&
                    queryController.text.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Nenhuma ocorrência encontrada.'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
    queryController.dispose();
  }

  Future<void> _saveAnnotation({
    required bool underline,
    int color = 0xFFFFE082,
  }) async {
    final selection = _selectedText;
    if (selection == null || selection.selectedText.trim().isEmpty) return;
    final cfi = selection.selectionCfi;
    try {
      await _annotationController.saveAnnotation(
        cfi: cfi,
        text: selection.selectedText,
        underline: underline,
        color: color,
      );
      _readerController.engine.clearSelection();
      if (mounted) setState(() => _selectedText = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a anotação.')),
        );
      }
    }
  }

  Future<void> _restoreAnnotations() =>
      _annotationController.restoreAnnotations();

  Future<void> _copySelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Trecho copiado para a área de transferência.'),
      ),
    );
  }

  Future<void> _shareSelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    if (!kIsWeb) {
      try {
        await _readerPlatformChannel.invokeMethod<void>('shareSelectedText', {
          'text': text,
          'title': _title(widget.book),
        });
        return;
      } on PlatformException {
        // Fall through to copy so the selected passage is never lost.
      } on MissingPluginException {
        // Web/iOS currently use the clipboard fallback.
      }
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Compartilhamento nativo indisponível; trecho copiado.',
          ),
        ),
      );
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
    if (!translate &&
        !RegExp(
          r"^[\p{L}][\p{L}\p{M}'’-]{0,79}$",
          unicode: true,
        ).hasMatch(text)) {
      _readerMessage('Selecione uma palavra para consultar o dicionário.');
      return;
    }
    if (translate && text.length > 1500) {
      _readerMessage('Selecione até 1.500 caracteres para traduzir.');
      return;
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
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Some Android devices have no handler installed.
    }
    _readerMessage('Não foi possível abrir a consulta no navegador.');
  }

  Future<void> _exportAnnotations() async {
    final annotations = _annotationController
        .readAnnotations()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (annotations.isEmpty) {
      _readerMessage('Este livro ainda não tem notas ou destaques.');
      return;
    }
    try {
      await FileSaver.instance.saveFile(
        name: 'anotacoes-epub-${widget.book['id']}',
        bytes: Uint8List.fromList(
          utf8.encode(
            epubAnnotationsMarkdown(_title(widget.book), annotations),
          ),
        ),
        fileExtension: 'md',
        mimeType: MimeType.custom,
        customMimeType: 'text/markdown',
      );
      _readerMessage('Arquivo Markdown gerado.');
    } catch (_) {
      _readerMessage('Não foi possível exportar as anotações.');
    }
  }

  Widget _selectionActions() => PopupMenuButton<String>(
    tooltip: 'Ações do trecho selecionado',
    onSelected: (action) {
      switch (action) {
        case 'dictionary':
          _lookupSelectedText(translate: false);
        case 'translate':
          _lookupSelectedText(translate: true);
        case 'copy':
          _copySelectedText();
        case 'share':
          _shareSelectedText();
        case 'underline':
          _saveAnnotation(underline: true);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'dictionary', child: Text('Consultar no Dicio')),
      PopupMenuItem(
        value: 'translate',
        child: Text('Traduzir no Google Tradutor'),
      ),
      PopupMenuItem(value: 'copy', child: Text('Copiar')),
      PopupMenuItem(value: 'share', child: Text('Compartilhar')),
      PopupMenuItem(value: 'underline', child: Text('Sublinhar')),
    ],
  );

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted || !_readerController.preferences.annotationSelectionMenu) return;
    setState(() => _selectedText = selection);
    if (kIsWeb) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Expanded(
              child: Text(
                'Trecho selecionado',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            PopupMenuButton<int>(
              tooltip: 'Escolher cor do destaque',
              onSelected: (color) =>
                  _saveAnnotation(underline: false, color: color),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
                PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
                PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
                PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text('Destacar'),
              ),
            ),
            _selectionActions(),
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }

  void _onRelocated(EpubLocation location) {
    if (!mounted || _applyingDisplay) return;
    if (_audioController.isSpeaking) {
      unawaited(_audioController.stop());
    }
    _sessionController.onRelocated(location);
    if (mounted) setState(() => _currentLocation = location);
    unawaited(_savePosition(location));
  }

  String? get _estimatedRemainingLabel =>
      _sessionController.estimatedRemainingLabel(_currentLocation?.progress);

  Future<void> _saveLocations(String locations) =>
      _readerController.saveLocations(locations);

  Future<void> _flushPosition() => _readerController.flushPosition();

  Future<void> _savePosition(EpubLocation location) =>
      _readerController.savePosition(location);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readerPlatformChannel.setMethodCallHandler(_handleReaderPlatformCall);
    _audioController.initialize();
    unawaited(_loadSettings());
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _readerController.preferences.showClock) {
        setState(() => _clockNow = DateTime.now());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_active == (state == AppLifecycleState.resumed)) return;
    _active = state == AppLifecycleState.resumed;
    unawaited(_syncVolumePageTurning());
    if (_active) {
      unawaited(_applySavedBrightness());
    } else {
      unawaited(_flushPosition());
      _stopReaderAudio();
      unawaited(_resetApplicationBrightness());
    }
  }

  void _stopReaderAudio() {
    unawaited(_audioController.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _active = false;
    _clockTimer?.cancel();
    unawaited(_readerController.dispose());
    _stopReaderAudio();
    _readerPlatformChannel.setMethodCallHandler(null);
    unawaited(_syncVolumePageTurning());
    unawaited(_resetApplicationBrightness());
    if (!kIsWeb &&
        _readerController.preferences.orientationLock == EpubReaderOrientationLock.current) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    super.dispose();
  }

  String get _clockLabel =>
      '${_clockNow.hour.toString().padLeft(2, '0')}:${_clockNow.minute.toString().padLeft(2, '0')}';

  Widget _readerFooter() {
    return EpubReaderFooter(
      backgroundColor: _backgroundColor,
      foregroundColor: _foregroundColor,
      progress: _currentLocation?.progress ?? _progress(widget.book),
      progressDisplay: _readerController.preferences.progressDisplay,
      locationReady: _locationReady,
      ttsSpeaking: _audioController.isSpeaking,
      spokenWord: _audioController.spokenWord,
      estimatedRemainingLabel: _estimatedRemainingLabel,
      chapterPage: _currentLocation?.chapterPage,
      chapterTotalPages: _currentLocation?.chapterTotalPages,
      showClock: _readerController.preferences.showClock,
      clockLabel: _clockLabel,
      failed: _failed,
      onPrevious: _readerController.engine.prev,
      onNext: _readerController.engine.next,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfi = widget.book['cfi'] as String?;
    final rawLocations = widget.book['locations'];
    final initialLocations = switch (rawLocations) {
      String value => value,
      List values => jsonEncode(values.whereType<String>().toList()),
      _ => null,
    };

    final reader =
        widget.readerViewOverride ??
        EpubViewer(
          epubController: _readerController.engine,
          epubSource: _readerController.source,
          initialCfi: cfi,
          initialLocations: initialLocations,
          displaySettings: EpubDisplaySettings(
            flow: _readerController.preferences.flow == EpubReaderFlow.scrolled
                ? EpubFlow.scrolled
                : EpubFlow.paginated,
            snap: true,
            fontSize: _fontSize,
            theme: _buildTheme(),
            allowScriptedContent: false,
            useSnapAnimationAndroid:
                _readerController.preferences.pageAnimation && _supportsAndroidReaderControls,
          ),
          onEpubLoaded: () {
            if (!mounted) return;
            _viewerReady = true;
            unawaited(_restoreAnnotations());
            unawaited(_applyDisplaySettings());
          },
          onLocationLoaded: () {
            if (mounted) setState(() => _locationReady = true);
          },
          onLocationsGenerated: (locations) {
            unawaited(_saveLocations(locations));
          },
          onChaptersLoaded: (chapters) {
            if (mounted) setState(() => _chapters = chapters);
          },
          onTextSelected: _onTextSelected,
          onDeselection: () {
            if (mounted) setState(() => _selectedText = null);
          },
          onFootnoteTapped: _showFootnote,
          onRelocated: _onRelocated,
          onTouchUp: (x, y) {
            if (mounted && x > 0.35 && x < 0.65 && y > 0.2 && y < 0.8) {
              setState(() => _controlsVisible = !_controlsVisible);
            }
          },
          onLoadError: (error) {
            if (!mounted) return;
            setState(() => _failed = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível abrir este EPUB: ${error.message}',
                ),
              ),
            );
          },
        );

    final page = Scaffold(
      backgroundColor: _backgroundColor,
      appBar: _controlsVisible
          ? AppBar(
              backgroundColor: _backgroundColor,
              foregroundColor: _foregroundColor,
              title: Text(
                _title(widget.book),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Ferramentas do livro',
                  onSelected: (value) {
                    switch (value) {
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
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'contents',
                      child: ListTile(
                        leading: Icon(Icons.menu_book_outlined),
                        title: Text('Sumário'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'search',
                      child: ListTile(
                        leading: Icon(Icons.search),
                        title: Text('Buscar no livro'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'bookmarks',
                      child: ListTile(
                        leading: Icon(Icons.bookmarks_outlined),
                        title: Text('Marcadores'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'annotations',
                      child: ListTile(
                        leading: Icon(Icons.collections_bookmark_outlined),
                        title: Text('Anotações e destaques'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'export-annotations',
                      child: Text('Exportar notas e destaques (.md)'),
                    ),
                  ],
                ),
                if (kIsWeb && _selectedText != null) ...[
                  _selectionActions(),
                  PopupMenuButton<int>(
                    tooltip: 'Destacar trecho selecionado',
                    icon: const Icon(Icons.highlight),
                    onSelected: (color) =>
                        _saveAnnotation(underline: false, color: color),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
                      PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
                      PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
                      PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Sublinhar trecho selecionado',
                    onPressed: () => _saveAnnotation(underline: true),
                    icon: const Icon(Icons.format_underlined),
                  ),
                  IconButton(
                    tooltip: 'Copiar trecho selecionado',
                    onPressed: _copySelectedText,
                    icon: const Icon(Icons.copy),
                  ),
                ],
                IconButton(
                  tooltip: 'Adicionar marcador',
                  onPressed: _failed ? null : _addBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: 'Personalizar leitura',
                  onPressed: _failed ? null : _showReadingSettings,
                  icon: const Icon(Icons.tune),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            reader,
            if (_readerController.preferences.rulerEnabled && _supportsAndroidReaderControls)
              Center(
                child: IgnorePointer(
                  child: Container(
                    height: _readerController.preferences.rulerHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Color(
                        _parseReaderHexColor(_readerController.preferences.rulerColor) ??
                            0xFFF5D76E,
                      ).withValues(alpha: _readerController.preferences.rulerOpacity),
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: const Color(0x99D6A600),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _controlsVisible ? _readerFooter() : null,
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
).hasMatch(normalized)) return null;
  return int.tryParse('FF$normalized', radix: 16);
}

double _progress(Map book) =>
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;


class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({
    super.key,
    required this.book,
    required this.box,
    this.positionSync,
    @visibleForTesting this.readerViewOverride,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;
  final EpubPositionSync? positionSync;

  /// Permite testar os controles sem inicializar o WebView nativo.
  @visibleForTesting
  final Widget? readerViewOverride;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage>
    with WidgetsBindingObserver {
  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  final EpubReaderPlatformAdapter _platformAdapter =
      EpubReaderPlatformAdapter(channel: _readerPlatformChannel);
  final EpubReaderSessionController _sessionController =
      EpubReaderSessionController();
  late final EpubReaderController _readerController = EpubReaderController(
    book: widget.book,
    library: widget.box,
    positionSync: widget.positionSync,
  );
  late final EpubReaderAnnotationController _annotationController =
      EpubReaderAnnotationController(
        bookId: widget.book['id'] as String,
        library: widget.box,
        engine: _readerController.engine,
      );
  bool _viewerReady = false;
  bool _active = true;
  bool _applyingDisplay = false;
  bool _displayPending = false;
  bool _failed = false;
  bool _controlsVisible = true;
  bool _settingsLoaded = false;
  bool _locationReady = false;
  EpubLocation? _currentLocation;
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  int _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 0.8;
  double _pageMargin = 8;
  double _verticalPageMargin = 12;
  double _screenBrightness = 0.5;
  late final EpubReaderAudioController _audioController =
      EpubReaderAudioController(
        engine: _readerController.engine,
        audio: _readerController.audio,
        preferences: () => _readerController.preferences,
        isActive: () => mounted && _active,
        onChanged: () {
          if (mounted) setState(() {});
        },
      );
  String _fontFamily = 'Georgia';
  String _readingTheme = 'light';
  String _alignment = 'left';

  bool get _supportsAndroidReaderControls =>
      _platformAdapter.supportsReaderControls;

  static const _fontFamilies = <String, String>{
    'Georgia': 'Georgia, serif',
    'Literata': 'Literata, Georgia, serif',
    'Palatino': 'Palatino, "Palatino Linotype", serif',
    'Times New Roman': '"Times New Roman", serif',
    'Arial': 'Arial, sans-serif',
    'Verdana': 'Verdana, sans-serif',
    'Roboto': 'Roboto, Arial, sans-serif',
    'Monospace': 'monospace',
  };

  Future<void> _saveReadingProfile() async {
    final name = (await _askThemeName(isProfile: true))?.trim();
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
    final name = (await _askThemeName(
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir perfil?'),
        content: Text('O perfil "$name" será removido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _readerController.deleteProfile(name);
    if (mounted) setState(() {});
  }

  Future<void> _applyReadingProfile(EpubReaderPreferences appearance) =>
      _updatePreferences(_readerController.preferences.withReadingAppearance(appearance));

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

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    _readerController.preferences = await _readerController.loadPreferences();
    if (!mounted) return;
    _fontSize = _readerController.preferences.fontSize.clamp(14, 40).toInt();
    _lineHeight = _readerController.preferences.lineHeight.clamp(1.0, 2.5).toDouble();
    _paragraphSpacing = _readerController.preferences.paragraphSpacing.clamp(0, 3).toDouble();
    _pageMargin = _readerController.preferences.pageMargin.clamp(0, 40).toDouble();
    _verticalPageMargin = _readerController.preferences.verticalPageMargin
        .clamp(0, 32)
        .toDouble();
    _fontFamily = _fontFamilies.containsKey(_readerController.preferences.fontFamily)
        ? _readerController.preferences.fontFamily
        : 'Georgia';
    _readingTheme = _readerController.preferences.theme.name;
    _alignment = _readerController.preferences.alignment.name;
    _settingsLoaded = true;
    _screenBrightness = _readerController.preferences.screenBrightness;
    setState(() {});
    unawaited(_applyDisplaySettings());
    await _syncVolumePageTurning();
    await _applySavedBrightness();
    if (!kIsWeb &&
        _readerController.preferences.orientationLock == EpubReaderOrientationLock.current &&
        mounted) {
      final orientation = MediaQuery.orientationOf(context);
      await SystemChrome.setPreferredOrientations(
        orientation == Orientation.portrait
            ? [DeviceOrientation.portraitUp]
            : [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ],
      );
    }
  }

  Future<void> _persistSettings() async {
    _readerController.preferences = _readerController.preferences.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      pageMargin: _pageMargin,
      verticalPageMargin: _verticalPageMargin,
      fontFamily: _fontFamily,
      theme: EpubReaderTheme.values.byName(_readingTheme),
      alignment: EpubReaderAlignment.values.byName(_alignment),
    );
    await _readerController.persistPreferences(_readerController.preferences);
  }

  Future<void> _updatePreferences(EpubReaderPreferences next) async {
    if (!mounted) return;
    setState(() {
      _readerController.preferences = next;
      _screenBrightness = next.screenBrightness;
      _fontSize = next.fontSize.clamp(14, 40).toInt();
      _lineHeight = next.lineHeight;
      _paragraphSpacing = next.paragraphSpacing;
      _pageMargin = next.pageMargin;
      _verticalPageMargin = next.verticalPageMargin;
      _fontFamily = _fontFamilies.containsKey(next.fontFamily)
          ? next.fontFamily
          : 'Georgia';
      _readingTheme = next.theme.name;
      _alignment = next.alignment.name;
    });
    unawaited(_applyDisplaySettings());
    await _persistSettings();
    await _syncVolumePageTurning();
  }

  Future<void> _syncVolumePageTurning() =>
      _platformAdapter.syncVolumePageTurning(
        enabled: mounted &&
            _active &&
            _readerController.preferences.volumePageTurning &&
            _readerController.preferences.flow == EpubReaderFlow.paginated,
      );

  Future<void> _applySavedBrightness() async {
    if (!mounted) return;
    await _platformAdapter.applySavedBrightness(
      active: _active,
      enabled: _readerController.preferences.screenBrightnessEnabled,
      brightness: _readerController.preferences.screenBrightness,
    );
  }

  Future<void> _resetApplicationBrightness() =>
      _platformAdapter.resetBrightness();

  Future<void> _setApplicationBrightness(double value) async {
    final applied = await _platformAdapter.setBrightness(value);
    if (applied && mounted) {
      await _updatePreferences(
        _readerController.preferences.copyWith(
          screenBrightness: value,
          screenBrightnessEnabled: true,
        ),
      );
      return;
    }
    if (!applied && mounted && _supportsAndroidReaderControls) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível ajustar o brilho neste aparelho.'),
        ),
      );
    }
  }

  Future<void> _chooseTtsVoice() async {
    try {
      final voices = await _audioController.availableVoices();
      if (!mounted) return;
      if (voices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nenhuma voz TTS foi encontrada no aparelho.'),
          ),
        );
        return;
      }
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Voz da leitura'),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: ListView.builder(
              itemCount: voices.length,
              itemBuilder: (_, index) {
                final voice = voices[index];
                final name = voice['name'] as String;
                final locale = voice['locale'] as String;
                final active =
                    name == _readerController.preferences.ttsVoiceName &&
                    locale == _readerController.preferences.ttsVoiceLocale;
                return ListTile(
                  title: Text(name),
                  subtitle: Text(locale),
                  trailing: active ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(dialogContext, voice),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
          ],
        ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar as vozes deste aparelho.'),
          ),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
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

  Future<void> _applyPreset(EpubReaderPreset preset) =>
      _updatePreferences(_readerController.preferences.applyPreset(preset));

  Future<void> _setFlow(EpubReaderFlow flow) async {
    await _updatePreferences(_readerController.preferences.copyWith(flow: flow));
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    if (kIsWeb) return;
    final orientation = MediaQuery.orientationOf(context);
    await _updatePreferences(_readerController.preferences.copyWith(orientationLock: lock));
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

  final EpubReaderThemeResolver _themeResolver =
      const EpubReaderThemeResolver();

  Color get _backgroundColor => _themeResolver.backgroundColor(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
      );

  Color get _foregroundColor => _themeResolver.foregroundColor(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
      );

  EpubTheme _buildTheme() => _themeResolver.build(
        preferences: _readerController.preferences,
        systemBrightness: Theme.of(context).brightness,
        fontFamilies: _fontFamilies,
      );

  Future<void> _applyDisplaySettings() async {
    if (!_settingsLoaded || !_viewerReady || !mounted) return;
    _displayPending = true;
    if (_applyingDisplay) return;

    _applyingDisplay = true;
    final anchor = _currentLocation?.startCfi ?? widget.book['cfi'] as String?;
    try {
      while (_displayPending && mounted) {
        _displayPending = false;
        final flow = _readerController.preferences.flow == EpubReaderFlow.scrolled
            ? EpubFlow.scrolled
            : EpubFlow.paginated;
        final size = _fontSize.toDouble();
        final theme = _buildTheme();
        await _readerController.engine.setFlow(flow: flow);
        if (!mounted) return;
        await _readerController.engine.setFontSize(fontSize: size);
        if (!mounted) return;
        await _readerController.engine.updateTheme(theme: theme);
      }
      if (mounted && anchor != null && anchor.isNotEmpty) {
        _readerController.engine.display(cfi: anchor);
      }
    } catch (error, stack) {
      debugPrint('Falha ao aplicar ajustes do EPUB: $error\n$stack');
    } finally {
      _applyingDisplay = false;
    }
  }

  Future<void> _resetSettings() async {
    await _resetApplicationBrightness();
    await _updatePreferences(
      const EpubReaderPreferences().copyWith(
        customThemes: _readerController.preferences.customThemes,
      ),
    );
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
      builder: (sheetContext) => DefaultTabController(
        length: 4,
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> update(Future<void> Function() action) async {
              await action();
              if (sheetContext.mounted) setSheetState(() {});
            }

            Widget fontTab() => EpubReaderFontSettingsTab(
              fontFamilies: _fontFamilies,
              selectedFontFamily: _fontFamily,
              fontSize: _fontSize,
              lineHeight: _lineHeight,
              paragraphSpacing: _paragraphSpacing,
              backgroundColor: _backgroundColor,
              foregroundColor: _foregroundColor,
              onFontFamilyChanged: (name) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    fontFamily: name,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onFontSizeChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    fontSize: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onLineHeightChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    lineHeight: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onParagraphSpacingChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    paragraphSpacing: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
            );

            Widget layoutTab() => EpubReaderLayoutSettingsTab(
              readingTheme: _readingTheme,
              useSystemTheme: _readerController.preferences.useSystemTheme,
              respectPublisherStyles:
                  _readerController.preferences.respectPublisherStyles,
              flow: _readerController.preferences.flow,
              pageMargin: _pageMargin,
              verticalPageMargin: _verticalPageMargin,
              alignment: _readerController.preferences.alignment,
              orientationLock: _readerController.preferences.orientationLock,
              isWeb: kIsWeb,
              onThemeChanged: (value) => update(() async {
                setState(() => _readingTheme = value);
                if (value == 'light') unawaited(_applyDisplaySettings());
                await _persistSettings();
                if (mounted) setState(() {});
              }),
              onUseSystemThemeChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(useSystemTheme: value),
                ),
              ),
              onRespectPublisherStylesChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    respectPublisherStyles: value,
                  ),
                ),
              ),
              onFlowChanged: (value) => update(() => _setFlow(value)),
              onPageMarginChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    pageMargin: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onVerticalPageMarginChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    verticalPageMargin: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onAlignmentChanged: (value) => update(
                () => _updatePreferences(
                  _readerController.preferences.copyWith(
                    alignment: value,
                    preset: EpubReaderPreset.custom,
                  ),
                ),
              ),
              onOrientationLockChanged: (value) =>
                  update(() => _setOrientationLock(value)),
            );

            Widget themesTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Temas predefinidos'),
                for (final item in [
                  (
                    EpubReaderPreset.compact,
                    'Compacto',
                    'Texto menor e leitura mais densa',
                  ),
                  (
                    EpubReaderPreset.standard,
                    'Padrão',
                    'Equilíbrio entre tamanho e espaçamento',
                  ),
                  (
                    EpubReaderPreset.large,
                    'Grande',
                    'Texto maior e mais espaçado',
                  ),
                  (
                    EpubReaderPreset.lowVision,
                    'Baixa visão',
                    'Fonte ampliada e contraste escuro',
                  ),
                ])
                  Card(
                    child: ListTile(
                      leading: Icon(
                        _readerController.preferences.preset == item.$1
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                      ),
                      title: Text(item.$2),
                      subtitle: Text(item.$3),
                      onTap: () => update(() => _applyPreset(item.$1)),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    final name = await _askThemeName();
                    if (name == null || name.trim().isEmpty) return;
                    if (_hasDuplicateThemeName(name)) {
                      _showThemeNameConflict();
                      return;
                    }
                    final theme = EpubReaderCustomTheme(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: name.trim(),
                      preferences: _readerController.preferences.copyWith(
                        customThemes: const [],
                      ),
                    );
                    await update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(
                          customThemes: [..._readerController.preferences.customThemes, theme],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Salvar configuração como tema'),
                ),
                if (_readerController.preferences.customThemes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Meus temas'),
                  for (final theme in _readerController.preferences.customThemes)
                    Card(
                      child: ListTile(
                        title: Text(theme.name),
                        subtitle: Text(
                          '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
                        ),
                        onTap: () => update(
                          () => _updatePreferences(
                            theme.preferences.copyWith(
                              customThemes: _readerController.preferences.customThemes,
                            ),
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'rename') {
                              final name = await _askThemeName(
                                initialValue: theme.name,
                              );
                              if (name == null || name.trim().isEmpty) return;
                              if (_hasDuplicateThemeName(
                                name,
                                excludingId: theme.id,
                              )) {
                                _showThemeNameConflict();
                                return;
                              }
                              final items = _readerController.preferences.customThemes
                                  .map(
                                    (t) => t.id == theme.id
                                        ? EpubReaderCustomTheme(
                                            id: t.id,
                                            name: name.trim(),
                                            preferences: t.preferences,
                                          )
                                        : t,
                                  )
                                  .toList();
                              await update(
                                () => _updatePreferences(
                                  _readerController.preferences.copyWith(customThemes: items),
                                ),
                              );
                            } else if (action == 'delete') {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Excluir tema?'),
                                  content: Text(
                                    'O tema "${theme.name}" será removido.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, true),
                                      child: const Text('Excluir'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !mounted) return;
                              await update(
                                () => _updatePreferences(
                                  _readerController.preferences.copyWith(
                                    customThemes: _readerController.preferences.customThemes
                                        .where((t) => t.id != theme.id)
                                        .toList(),
                                  ),
                                ),
                              );
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text('Renomear'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Excluir'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                const Text('Perfis de leitura'),
                for (final (name, appearance) in [
                  (
                    'Leitura noturna',
                    const EpubReaderPreferences(theme: EpubReaderTheme.dark),
                  ),
                  (
                    'Texto ampliado',
                    EpubReaderPreferences.presetFor(EpubReaderPreset.large),
                  ),
                  (
                    'Leitura rápida',
                    EpubReaderPreferences.presetFor(EpubReaderPreset.compact),
                  ),
                ])
                  ListTile(
                    leading: const Icon(Icons.book_outlined),
                    title: Text(name),
                    onTap: () => update(() => _applyReadingProfile(appearance)),
                  ),
                for (final entry in _readerController.readProfiles().entries)
                  ListTile(
                    leading: const Icon(Icons.bookmark_outline),
                    title: Text(entry.key),
                    onTap: () => update(
                      () => _applyReadingProfile(
                        EpubReaderPreferences.decode(entry.value),
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Opções do perfil ${entry.key}',
                      onSelected: (action) async {
                        if (action == 'rename') {
                          await update(() => _renameReadingProfile(entry.key));
                        } else if (action == 'delete') {
                          await update(() => _deleteReadingProfile(entry.key));
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Renomear')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('Salvar ajustes como perfil'),
                  onTap: () => update(_saveReadingProfile),
                ),
              ],
            );

            Widget moreTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Preferências de leitura'),
                  subtitle: Text(
                    'Os ajustes são salvos neste livro. O padrão da conta é usado em livros sem ajustes próprios.',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.save_outlined),
                  title: const Text('Salvar como padrão da conta'),
                  onTap: () => update(_saveAccountDefaults),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_backup_restore),
                  title: const Text('Aplicar padrão da conta neste livro'),
                  enabled: widget.box.get(EpubReaderController.accountSettingsKey) is String,
                  onTap: () => update(_applyAccountDefaults),
                ),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Régua de leitura'),
                  subtitle: const Text(
                    'Sobreposição visual disponível apenas no Android nesta versão.',
                  ),
                  value:
                      _readerController.preferences.rulerEnabled &&
                      _supportsAndroidReaderControls,
                  onChanged: !_supportsAndroidReaderControls
                      ? null
                      : (v) => update(
                          () => _updatePreferences(
                            _readerController.preferences.copyWith(rulerEnabled: v),
                          ),
                        ),
                ),
                if (_supportsAndroidReaderControls &&
                    _readerController.preferences.rulerEnabled) ...[
                  const SizedBox(height: 8),
                  const Text('Cor da régua'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in const [
                        ('Amarelo', '#F5D76E'),
                        ('Verde', '#A5D6A7'),
                        ('Azul', '#90CAF9'),
                        ('Rosa', '#F48FB1'),
                      ])
                        ChoiceChip(
                          label: Text(option.$1),
                          selected: _readerController.preferences.rulerColor == option.$2,
                          onSelected: (_) => update(
                            () => _updatePreferences(
                              _readerController.preferences.copyWith(rulerColor: option.$2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  EpubReaderSliderControl(
                    label: 'Opacidade da régua',
                    value: '${(_readerController.preferences.rulerOpacity * 100).round()}%',
                    current: _readerController.preferences.rulerOpacity,
                    min: 0.05,
                    max: 0.8,
                    divisions: 15,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(rulerOpacity: v),
                      ),
                    ),
                  ),
                  EpubReaderSliderControl(
                    label: 'Altura da régua',
                    value: '${_readerController.preferences.rulerHeight.round()} px',
                    current: _readerController.preferences.rulerHeight,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(rulerHeight: v),
                      ),
                    ),
                  ),
                ],
                const Divider(),
                const Text('Progresso da leitura'),
                SegmentedButton<EpubReaderProgressDisplay>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.location,
                      icon: Icon(Icons.percent),
                      label: Text('Localização'),
                    ),
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.timeRemaining,
                      icon: Icon(Icons.schedule),
                      label: Text('Tempo restante'),
                    ),
                    ButtonSegment(
                      value: EpubReaderProgressDisplay.hidden,
                      icon: Icon(Icons.visibility_off),
                      label: Text('Ocultar'),
                    ),
                  ],
                  selected: {_readerController.preferences.progressDisplay},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(progressDisplay: v.first),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar relógio'),
                  value: _readerController.preferences.showClock,
                  onChanged: (v) => update(
                    () =>
                        _updatePreferences(_readerController.preferences.copyWith(showClock: v)),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ações ao selecionar texto'),
                  value: _readerController.preferences.annotationSelectionMenu,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(annotationSelectionMenu: v),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Leitura em voz alta'),
                  subtitle: const Text(
                    'Lê a página atual, permite pausar/continuar e acompanha a palavra falada no indicador. Avance para outra página e inicie novamente.',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_audioController.isSpeaking)
                        IconButton.filledTonal(
                          tooltip: _audioController.isPaused
                              ? 'Continuar leitura'
                              : 'Pausar leitura',
                          onPressed: _failed
                              ? null
                              : _audioController.isPaused
                              ? _resumeTts
                              : _pauseTts,
                          icon: Icon(
                            _audioController.isPaused ? Icons.play_arrow : Icons.pause,
                          ),
                        ),
                      IconButton.filledTonal(
                        tooltip: _audioController.isSpeaking
                            ? 'Parar leitura'
                            : 'Ler página atual',
                        onPressed: _failed ? null : _startOrStopTts,
                        icon: Icon(
                          _audioController.isSpeaking ? Icons.stop : Icons.play_arrow,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Velocidade da leitura em voz alta'),
                  subtitle: Text(
                    '${(_readerController.preferences.speechRate * 100).round()}% da escala do motor de voz',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Voz utilizada'),
                  subtitle: Text(
                    _readerController.preferences.ttsVoiceName == null
                        ? 'Voz padrão do aparelho'
                        : '${_readerController.preferences.ttsVoiceName} · ${_readerController.preferences.ttsVoiceLocale ?? ''}',
                  ),
                  trailing: const Icon(Icons.record_voice_over_outlined),
                  onTap: _chooseTtsVoice,
                ),
                Slider(
                  value: _readerController.preferences.speechRate.clamp(0.25, 1.0),
                  min: 0.25,
                  max: 1.0,
                  divisions: 15,
                  label: '${(_readerController.preferences.speechRate * 100).round()}%',
                  onChanged: (value) => update(
                    () => _updatePreferences(
                      _readerController.preferences.copyWith(speechRate: value),
                    ),
                  ),
                ),
                if (_supportsAndroidReaderControls)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.volume_up_outlined),
                    title: const Text('Botões de volume viram páginas'),
                    subtitle: Text(
                      _readerController.preferences.flow == EpubReaderFlow.paginated
                          ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                          : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
                    ),
                    value: _readerController.preferences.volumePageTurning,
                    onChanged: _readerController.preferences.flow != EpubReaderFlow.paginated
                        ? null
                        : (enabled) => update(
                            () => _updatePreferences(
                              _readerController.preferences.copyWith(volumePageTurning: enabled),
                            ),
                          ),
                  ),
                if (_supportsAndroidReaderControls) ...[
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.brightness_6_outlined),
                    title: const Text('Brilho durante a leitura'),
                    subtitle: const Text(
                      'Ajusta somente a janela do aplicativo. O brilho original é restaurado ao fechar o leitor.',
                    ),
                    trailing: Text('${(_screenBrightness * 100).round()}%'),
                  ),
                  Slider(
                    value: _screenBrightness.clamp(0.0, 1.0),
                    min: 0,
                    max: 1,
                    divisions: 20,
                    label: '${(_screenBrightness * 100).round()}%',
                    onChanged: (value) =>
                        update(() => _setApplicationBrightness(value)),
                  ),
                ],
                if (_supportsAndroidReaderControls)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.auto_awesome_motion_outlined),
                    title: const Text('Animação de encaixe Android'),
                    subtitle: const Text(
                      'Usa a animação nativa de snap da engine. Experimental: a engine documenta possível falha no callback de progresso enquanto a animação está ativa.',
                    ),
                    value: _readerController.preferences.pageAnimation,
                    onChanged: (enabled) => update(
                      () => _updatePreferences(
                        _readerController.preferences.copyWith(pageAnimation: enabled),
                      ),
                    ),
                  ),
              ],
            );

            return SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Personalizar leitura',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => update(_resetSettings),
                          child: const Text('Restaurar'),
                        ),
                      ],
                    ),
                  ),
                  const TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'Fonte'),
                      Tab(text: 'Layout'),
                      Tab(text: 'Temas'),
                      Tab(text: 'Mais'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        fontTab(),
                        layoutTab(),
                        themesTab(),
                        moreTab(),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  bool _hasDuplicateThemeName(String name, {String? excludingId}) {
    final normalized = name.trim().toLowerCase();
    return _readerController.preferences.customThemes.any(
      (theme) =>
          theme.id != excludingId &&
          theme.name.trim().toLowerCase() == normalized,
    );
  }

  void _showThemeNameConflict() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Já existe um tema com esse nome.')),
    );
  }

  Future<String?> _askThemeName({
    String initialValue = '',
    bool isProfile = false,
  }) async {
    var name = initialValue;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isProfile
              ? initialValue.isEmpty
                    ? 'Novo perfil de leitura'
                    : 'Renomear perfil de leitura'
              : initialValue.isEmpty
              ? 'Novo tema'
              : 'Renomear tema',
        ),
        content: TextFormField(
          initialValue: initialValue,
          onChanged: (value) => name = value,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            labelText: isProfile ? 'Nome do perfil' : 'Nome do tema',
          ),
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, name),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }


  Future<void> _addBookmark() async {
    try {
      final location = await _readerController.engine.getCurrentLocation();
      final saved = await _annotationController.addBookmark(location);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Marcador salvo.' : 'Esta posição já está marcada.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar o marcador.')),
        );
      }
    }
  }

  Future<void> _showBookmarks() async {
    final bookmarks = _annotationController.readBookmarks();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.55,
          child: Column(
            children: [
              const ListTile(
                title: Text(
                  'Marcadores',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: bookmarks.isEmpty
                    ? const Center(
                        child: Text('Você ainda não salvou marcadores.'),
                      )
                    : ListView.builder(
                        itemCount: bookmarks.length,
                        itemBuilder: (_, index) {
                          final item = bookmarks[index];
                          final progress =
                              ((item['progress'] as num?)?.toDouble() ?? 0)
                                  .clamp(0.0, 1.0);
                          return ListTile(
                            leading: const Icon(Icons.bookmark_outline),
                            title: Text('Posição ${(progress * 100).round()}%'),
                            subtitle: Text(item['createdAt'] as String? ?? ''),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _readerController.engine.display(cfi: item['cfi'] as String);
                            },
                            trailing: IconButton(
                              tooltip: 'Excluir marcador',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await _annotationController.deleteBookmark(
                                  item['cfi'] as String,
                                );
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                await _showBookmarks();
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _editAnnotationNote(Map<String, dynamic> annotation) async {
    final controller = TextEditingController(
      text: annotation['note'] as String? ?? '',
    );
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nota da anotação'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'Escreva uma observação sobre este trecho…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Salvar nota'),
          ),
        ],
      ),
    );
    if (shouldSave != true) {
      controller.dispose();
      return false;
    }

    final cfi = annotation['cfi'];
    if (cfi is String && cfi.isNotEmpty) {
      await _annotationController.updateAnnotationNote(
        cfi: cfi,
        note: controller.text.trim(),
      );
      annotation['note'] = controller.text.trim();
    }
    controller.dispose();
    return true;
  }

  Future<void> _showAnnotations() async {
    final annotations = _annotationController.readAnnotations();
    final searchController = TextEditingController();
    var typeFilter = 'all';
    var sortOrder = 'recent';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final query = searchController.text.trim().toLowerCase();
          final visible = annotations.where((item) {
            final type = item['type'] == 'underline'
                ? 'underline'
                : 'highlight';
            final matchesType = typeFilter == 'all' || type == typeFilter;
            final searchable = '${item['text'] ?? ''} ${item['note'] ?? ''}'
                .toLowerCase();
            return matchesType && (query.isEmpty || searchable.contains(query));
          }).toList();
          visible.sort((left, right) {
            if (sortOrder == 'alphabetical') {
              return (left['text'] as String? ?? '').toLowerCase().compareTo(
                (right['text'] as String? ?? '').toLowerCase(),
              );
            }
            final leftDate = DateTime.tryParse(
              left['createdAt'] as String? ?? '',
            );
            final rightDate = DateTime.tryParse(
              right['createdAt'] as String? ?? '',
            );
            final comparison =
                (leftDate ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
                  rightDate ?? DateTime.fromMillisecondsSinceEpoch(0),
                );
            return sortOrder == 'oldest' ? comparison : -comparison;
          });

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.78,
              child: Column(
                children: [
                  const ListTile(
                    title: Text(
                      'Anotações e destaques',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Pesquise, filtre e organize os trechos salvos neste livro.',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Buscar no trecho ou na nota',
                        suffixIcon: searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpar busca',
                                onPressed: () {
                                  searchController.clear();
                                  setSheetState(() {});
                                },
                                icon: const Icon(Icons.close),
                              ),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('Todas'),
                                  selected: typeFilter == 'all',
                                  onSelected: (_) =>
                                      setSheetState(() => typeFilter = 'all'),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: const Text('Destaques'),
                                  selected: typeFilter == 'highlight',
                                  onSelected: (_) => setSheetState(
                                    () => typeFilter = 'highlight',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: const Text('Sublinhados'),
                                  selected: typeFilter == 'underline',
                                  onSelected: (_) => setSheetState(
                                    () => typeFilter = 'underline',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Ordenar anotações',
                          initialValue: sortOrder,
                          onSelected: (value) =>
                              setSheetState(() => sortOrder = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'recent',
                              child: Text('Mais recentes'),
                            ),
                            PopupMenuItem(
                              value: 'oldest',
                              child: Text('Mais antigas'),
                            ),
                            PopupMenuItem(
                              value: 'alphabetical',
                              child: Text('Ordem alfabética'),
                            ),
                          ],
                          icon: const Icon(Icons.sort),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${visible.length} de ${annotations.length} anotações',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  Expanded(
                    child: annotations.isEmpty
                        ? const Center(
                            child: Text('Você ainda não salvou anotações.'),
                          )
                        : visible.isEmpty
                        ? const Center(
                            child: Text(
                              'Nenhuma anotação corresponde à busca.',
                            ),
                          )
                        : ListView.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              final cfi = item['cfi'] as String? ?? '';
                              final isUnderline = item['type'] == 'underline';
                              final selectedText =
                                  (item['text'] as String? ?? '').trim();
                              return ListTile(
                                leading: Icon(
                                  isUnderline
                                      ? Icons.format_underlined
                                      : Icons.highlight,
                                ),
                                title: Text(
                                  selectedText.isEmpty
                                      ? 'Trecho sem texto salvo'
                                      : selectedText,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  [
                                        isUnderline ? 'Sublinhado' : 'Destaque',
                                        (item['note'] as String? ?? '').trim(),
                                      ]
                                      .where((value) => value.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: cfi.isEmpty
                                    ? null
                                    : () {
                                        Navigator.pop(sheetContext);
                                        _readerController.engine.display(cfi: cfi);
                                      },
                                trailing: Wrap(
                                  spacing: 0,
                                  children: [
                                    IconButton(
                                      tooltip: 'Editar nota',
                                      icon: const Icon(Icons.edit_note),
                                      onPressed: () async {
                                        final changed =
                                            await _editAnnotationNote(item);
                                        if (changed && sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Excluir anotação',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () async {
                                        if (cfi.isNotEmpty) {
                                          await _annotationController
                                              .deleteAnnotation(
                                                cfi,
                                                underline: isUnderline,
                                              );
                                        }
                                        annotations.removeWhere(
                                          (entry) => entry['cfi'] == cfi,
                                        );
                                        if (sheetContext.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchController.dispose();
  }

  Future<void> _showFootnote(EpubFootnote note) async {
    final content = note.text.trim();
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            content.isEmpty ? 'Nota de rodapé sem texto extraído.' : content,
          ),
          duration: const Duration(seconds: 12),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nota de rodapé',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  content.isEmpty
                      ? 'Esta nota não possui texto extraído.'
                      : content,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showContents() async {
    if (_chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O sumário ainda não foi carregado.')),
      );
      return;
    }
    Widget chapterTile(EpubChapter chapter, int depth) => Padding(
      padding: EdgeInsets.only(left: depth * 16.0),
      child: Column(
        children: [
          ListTile(
            dense: true,
            title: Text(
              chapter.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () {
              Navigator.pop(context);
              _readerController.engine.display(cfi: chapter.href);
            },
          ),
          for (final child in chapter.subitems) chapterTile(child, depth + 1),
        ],
      ),
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ListView(
            children: [
              const ListTile(
                title: Text(
                  'Sumário',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final chapter in _chapters) chapterTile(chapter, 0),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _searchBook() async {
    final queryController = TextEditingController();
    List<EpubSearchResult> results = [];
    bool searching = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Buscar no livro'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: queryController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Digite uma palavra ou frase',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: searching
                          ? null
                          : () async {
                              final query = queryController.text.trim();
                              if (query.isEmpty) return;
                              setDialogState(() {
                                searching = true;
                                error = null;
                              });
                              try {
                                final found = await _readerController.engine
                                    .search(query: query)
                                    .timeout(const Duration(seconds: 20));
                                setDialogState(() => results = found);
                              } catch (_) {
                                setDialogState(
                                  () => error = 'A busca demorou demais ou não pôde ser concluída.',
                                );
                              } finally {
                                setDialogState(() => searching = false);
                              }
                            },
                    ),
                  ),
                  onSubmitted: (_) async {
                    final query = queryController.text.trim();
                    if (query.isEmpty || searching) return;
                    setDialogState(() {
                      searching = true;
                      error = null;
                    });
                    try {
                      final found = await _readerController.engine
                          .search(query: query)
                          .timeout(const Duration(seconds: 20));
                      setDialogState(() => results = found);
                    } catch (_) {
                      setDialogState(
                        () => error =
                            'A busca demorou demais ou não pôde ser concluída.',
                      );
                    } finally {
                      setDialogState(() => searching = false);
                    }
                  },
                ),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!searching && results.isNotEmpty)
                  SizedBox(
                    height: 280,
                    child: ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, index) => ListTile(
                        title: Text(
                          results[index].excerpt,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          Navigator.pop(dialogContext);
                          _readerController.engine.display(cfi: results[index].cfi);
                        },
                      ),
                    ),
                  ),
                if (!searching &&
                    results.isEmpty &&
                    error == null &&
                    queryController.text.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Nenhuma ocorrência encontrada.'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
    queryController.dispose();
  }

  Future<void> _saveAnnotation({
    required bool underline,
    int color = 0xFFFFE082,
  }) async {
    final selection = _selectedText;
    if (selection == null || selection.selectedText.trim().isEmpty) return;
    final cfi = selection.selectionCfi;
    try {
      await _annotationController.saveAnnotation(
        cfi: cfi,
        text: selection.selectedText,
        underline: underline,
        color: color,
      );
      _readerController.engine.clearSelection();
      if (mounted) setState(() => _selectedText = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a anotação.')),
        );
      }
    }
  }

  Future<void> _restoreAnnotations() =>
      _annotationController.restoreAnnotations();

  Future<void> _copySelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Trecho copiado para a área de transferência.'),
      ),
    );
  }

  Future<void> _shareSelectedText() async {
    final text = _selectedText?.selectedText.trim();
    if (text == null || text.isEmpty) return;
    if (!kIsWeb) {
      try {
        await _readerPlatformChannel.invokeMethod<void>('shareSelectedText', {
          'text': text,
          'title': _title(widget.book),
        });
        return;
      } on PlatformException {
        // Fall through to copy so the selected passage is never lost.
      } on MissingPluginException {
        // Web/iOS currently use the clipboard fallback.
      }
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Compartilhamento nativo indisponível; trecho copiado.',
          ),
        ),
      );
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
    if (!translate &&
        !RegExp(
          r"^[\p{L}][\p{L}\p{M}'’-]{0,79}$",
          unicode: true,
        ).hasMatch(text)) {
      _readerMessage('Selecione uma palavra para consultar o dicionário.');
      return;
    }
    if (translate && text.length > 1500) {
      _readerMessage('Selecione até 1.500 caracteres para traduzir.');
      return;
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
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Some Android devices have no handler installed.
    }
    _readerMessage('Não foi possível abrir a consulta no navegador.');
  }

  Future<void> _exportAnnotations() async {
    final annotations = _annotationController
        .readAnnotations()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (annotations.isEmpty) {
      _readerMessage('Este livro ainda não tem notas ou destaques.');
      return;
    }
    try {
      await FileSaver.instance.saveFile(
        name: 'anotacoes-epub-${widget.book['id']}',
        bytes: Uint8List.fromList(
          utf8.encode(
            epubAnnotationsMarkdown(_title(widget.book), annotations),
          ),
        ),
        fileExtension: 'md',
        mimeType: MimeType.custom,
        customMimeType: 'text/markdown',
      );
      _readerMessage('Arquivo Markdown gerado.');
    } catch (_) {
      _readerMessage('Não foi possível exportar as anotações.');
    }
  }

  Widget _selectionActions() => PopupMenuButton<String>(
    tooltip: 'Ações do trecho selecionado',
    onSelected: (action) {
      switch (action) {
        case 'dictionary':
          _lookupSelectedText(translate: false);
        case 'translate':
          _lookupSelectedText(translate: true);
        case 'copy':
          _copySelectedText();
        case 'share':
          _shareSelectedText();
        case 'underline':
          _saveAnnotation(underline: true);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'dictionary', child: Text('Consultar no Dicio')),
      PopupMenuItem(
        value: 'translate',
        child: Text('Traduzir no Google Tradutor'),
      ),
      PopupMenuItem(value: 'copy', child: Text('Copiar')),
      PopupMenuItem(value: 'share', child: Text('Compartilhar')),
      PopupMenuItem(value: 'underline', child: Text('Sublinhar')),
    ],
  );

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted || !_readerController.preferences.annotationSelectionMenu) return;
    setState(() => _selectedText = selection);
    if (kIsWeb) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Expanded(
              child: Text(
                'Trecho selecionado',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            PopupMenuButton<int>(
              tooltip: 'Escolher cor do destaque',
              onSelected: (color) =>
                  _saveAnnotation(underline: false, color: color),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
                PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
                PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
                PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text('Destacar'),
              ),
            ),
            _selectionActions(),
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }

  void _onRelocated(EpubLocation location) {
    if (!mounted || _applyingDisplay) return;
    if (_audioController.isSpeaking) {
      unawaited(_audioController.stop());
    }
    _sessionController.onRelocated(location);
    if (mounted) setState(() => _currentLocation = location);
    unawaited(_savePosition(location));
  }

  String? get _estimatedRemainingLabel =>
      _sessionController.estimatedRemainingLabel(_currentLocation?.progress);

  Future<void> _saveLocations(String locations) =>
      _readerController.saveLocations(locations);

  Future<void> _flushPosition() => _readerController.flushPosition();

  Future<void> _savePosition(EpubLocation location) =>
      _readerController.savePosition(location);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readerPlatformChannel.setMethodCallHandler(_handleReaderPlatformCall);
    _audioController.initialize();
    unawaited(_loadSettings());
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _readerController.preferences.showClock) {
        setState(() => _clockNow = DateTime.now());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_active == (state == AppLifecycleState.resumed)) return;
    _active = state == AppLifecycleState.resumed;
    unawaited(_syncVolumePageTurning());
    if (_active) {
      unawaited(_applySavedBrightness());
    } else {
      unawaited(_flushPosition());
      _stopReaderAudio();
      unawaited(_resetApplicationBrightness());
    }
  }

  void _stopReaderAudio() {
    unawaited(_audioController.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _active = false;
    _clockTimer?.cancel();
    unawaited(_readerController.dispose());
    _stopReaderAudio();
    _readerPlatformChannel.setMethodCallHandler(null);
    unawaited(_syncVolumePageTurning());
    unawaited(_resetApplicationBrightness());
    if (!kIsWeb &&
        _readerController.preferences.orientationLock == EpubReaderOrientationLock.current) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    super.dispose();
  }

  String get _clockLabel =>
      '${_clockNow.hour.toString().padLeft(2, '0')}:${_clockNow.minute.toString().padLeft(2, '0')}';

  Widget _readerFooter() {
    return EpubReaderFooter(
      backgroundColor: _backgroundColor,
      foregroundColor: _foregroundColor,
      progress: _currentLocation?.progress ?? _progress(widget.book),
      progressDisplay: _readerController.preferences.progressDisplay,
      locationReady: _locationReady,
      ttsSpeaking: _audioController.isSpeaking,
      spokenWord: _audioController.spokenWord,
      estimatedRemainingLabel: _estimatedRemainingLabel,
      chapterPage: _currentLocation?.chapterPage,
      chapterTotalPages: _currentLocation?.chapterTotalPages,
      showClock: _readerController.preferences.showClock,
      clockLabel: _clockLabel,
      failed: _failed,
      onPrevious: _readerController.engine.prev,
      onNext: _readerController.engine.next,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfi = widget.book['cfi'] as String?;
    final rawLocations = widget.book['locations'];
    final initialLocations = switch (rawLocations) {
      String value => value,
      List values => jsonEncode(values.whereType<String>().toList()),
      _ => null,
    };

    final reader =
        widget.readerViewOverride ??
        EpubViewer(
          epubController: _readerController.engine,
          epubSource: _readerController.source,
          initialCfi: cfi,
          initialLocations: initialLocations,
          displaySettings: EpubDisplaySettings(
            flow: _readerController.preferences.flow == EpubReaderFlow.scrolled
                ? EpubFlow.scrolled
                : EpubFlow.paginated,
            snap: true,
            fontSize: _fontSize,
            theme: _buildTheme(),
            allowScriptedContent: false,
            useSnapAnimationAndroid:
                _readerController.preferences.pageAnimation && _supportsAndroidReaderControls,
          ),
          onEpubLoaded: () {
            if (!mounted) return;
            _viewerReady = true;
            unawaited(_restoreAnnotations());
            unawaited(_applyDisplaySettings());
          },
          onLocationLoaded: () {
            if (mounted) setState(() => _locationReady = true);
          },
          onLocationsGenerated: (locations) {
            unawaited(_saveLocations(locations));
          },
          onChaptersLoaded: (chapters) {
            if (mounted) setState(() => _chapters = chapters);
          },
          onTextSelected: _onTextSelected,
          onDeselection: () {
            if (mounted) setState(() => _selectedText = null);
          },
          onFootnoteTapped: _showFootnote,
          onRelocated: _onRelocated,
          onTouchUp: (x, y) {
            if (mounted && x > 0.35 && x < 0.65 && y > 0.2 && y < 0.8) {
              setState(() => _controlsVisible = !_controlsVisible);
            }
          },
          onLoadError: (error) {
            if (!mounted) return;
            setState(() => _failed = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível abrir este EPUB: ${error.message}',
                ),
              ),
            );
          },
        );

    final page = Scaffold(
      backgroundColor: _backgroundColor,
      appBar: _controlsVisible
          ? AppBar(
              backgroundColor: _backgroundColor,
              foregroundColor: _foregroundColor,
              title: Text(
                _title(widget.book),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Ferramentas do livro',
                  onSelected: (value) {
                    switch (value) {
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
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'contents',
                      child: ListTile(
                        leading: Icon(Icons.menu_book_outlined),
                        title: Text('Sumário'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'search',
                      child: ListTile(
                        leading: Icon(Icons.search),
                        title: Text('Buscar no livro'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'bookmarks',
                      child: ListTile(
                        leading: Icon(Icons.bookmarks_outlined),
                        title: Text('Marcadores'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'annotations',
                      child: ListTile(
                        leading: Icon(Icons.collections_bookmark_outlined),
                        title: Text('Anotações e destaques'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'export-annotations',
                      child: Text('Exportar notas e destaques (.md)'),
                    ),
                  ],
                ),
                if (kIsWeb && _selectedText != null) ...[
                  _selectionActions(),
                  PopupMenuButton<int>(
                    tooltip: 'Destacar trecho selecionado',
                    icon: const Icon(Icons.highlight),
                    onSelected: (color) =>
                        _saveAnnotation(underline: false, color: color),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
                      PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
                      PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
                      PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Sublinhar trecho selecionado',
                    onPressed: () => _saveAnnotation(underline: true),
                    icon: const Icon(Icons.format_underlined),
                  ),
                  IconButton(
                    tooltip: 'Copiar trecho selecionado',
                    onPressed: _copySelectedText,
                    icon: const Icon(Icons.copy),
                  ),
                ],
                IconButton(
                  tooltip: 'Adicionar marcador',
                  onPressed: _failed ? null : _addBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: 'Personalizar leitura',
                  onPressed: _failed ? null : _showReadingSettings,
                  icon: const Icon(Icons.tune),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            reader,
            if (_readerController.preferences.rulerEnabled && _supportsAndroidReaderControls)
              Center(
                child: IgnorePointer(
                  child: Container(
                    height: _readerController.preferences.rulerHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Color(
                        _parseReaderHexColor(_readerController.preferences.rulerColor) ??
                            0xFFF5D76E,
                      ).withValues(alpha: _readerController.preferences.rulerOpacity),
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: const Color(0x99D6A600),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _controlsVisible ? _readerFooter() : null,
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
