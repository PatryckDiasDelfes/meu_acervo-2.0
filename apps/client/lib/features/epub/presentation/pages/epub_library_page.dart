import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show compute, defaultTargetPlatform, kIsWeb, TargetPlatform, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/epub/data/epub_import.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Biblioteca local de arquivos EPUB.
///
/// Os bytes e a posição de leitura ficam no armazenamento local do aplicativo.
/// No navegador, o Hive CE usa IndexedDB; nos dispositivos, usa armazenamento
/// persistente do aplicativo.
class EpubLibraryPage extends StatefulWidget {
  const EpubLibraryPage({super.key, required this.accountId});

  final String accountId;

  @override
  State<EpubLibraryPage> createState() => _EpubLibraryPageState();
}

class _EpubLibraryPageState extends State<EpubLibraryPage> {
  static const _layoutKey = '__layout';
  late final Future<Box<dynamic>> _boxFuture = _openLibrary();
  _ReadingStatus? _filter;

  Future<Box<dynamic>> _openLibrary() async {
    final box = await Hive.openBox<dynamic>('epub_library_${widget.accountId}');
    unawaited(_loadOlderBookCovers(box));
    return box;
  }

  Future<void> _loadOlderBookCovers(Box<dynamic> box) async {
    for (final key in box.keys.toList()) {
      if (!mounted || !box.isOpen) return;
      final book = box.get(key);
      if (book is! Map ||
          book['metadataLoaded'] == true ||
          book['bytes'] is! List) {
        continue;
      }

      EpubDetails? details;
      try {
        details = await compute(
          inspectEpubBook,
          _bookBytes(book['bytes'] as List),
        );
      } on FormatException {
        // Keep the original record when an older EPUB cannot be inspected.
      } catch (_) {
        continue;
      }
      if (!mounted || !box.isOpen) return;
      final current = box.get(key);
      if (current is! Map) continue;
      try {
        await box.put(key, {
          ...current,
          'title': ?details?.title,
          'cover': ?details?.cover,
          'metadataLoaded': true,
        });
      } catch (_) {
        continue;
      }
      if (mounted) setState(() {});
    }
  }

  bool _importing = false;
  String? _error;

  Future<void> _importBook() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Livro EPUB', extensions: ['epub']),
        ],
      );
      if (file == null) return;

      final name = file.name.trim();
      if (!name.toLowerCase().endsWith('.epub')) {
        throw const FormatException('Selecione um arquivo .epub.');
      }
      if (await file.length() > epubImportLimit) {
        throw const FormatException('Selecione um EPUB de até 25 MiB.');
      }
      final content = BytesBuilder(copy: false);
      await for (final chunk in file.openRead()) {
        if (content.length + chunk.length > epubImportLimit) {
          throw const FormatException('Selecione um EPUB de até 25 MiB.');
        }
        content.add(chunk);
      }
      final bytes = content.takeBytes();
      final details = await compute(inspectEpubBook, bytes);

      final box = await _boxFuture;
      if (!mounted) return;
      final existing = findImportedEpub(box.values, bytes, details.hash);
      if (existing != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Este EPUB já está na biblioteca.'),
            action: SnackBarAction(
              label: 'Abrir',
              onPressed: () {
                if (mounted) _openBook(box, existing);
              },
            ),
          ),
        );
        return;
      }

      final id = const Uuid().v4();
      await box.put(id, <String, dynamic>{
        'id': id,
        'name': name,
        'bytes': bytes,
        'sha256': details.hash,
        'metadataLoaded': true,
        'title': details.title,
        'cover': details.cover,
        'cfi': null,
        'progress': 0.0,
        'addedAt': DateTime.now().toIso8601String(),
      });
      if (mounted) setState(() {});
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível salvar o EPUB neste dispositivo.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _removeBook(Box<dynamic> box, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover livro?'),
        content: const Text('O arquivo EPUB será removido deste dispositivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await box.delete(id);
    if (mounted) setState(() {});
  }

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EpubReaderPage(book: book, box: box),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _bookAction(
    Box<dynamic> box,
    Map<String, dynamic> book,
    bool remove,
  ) async {
    final id = book['id'] as String;
    if (remove) return _removeBook(box, id);
    final current = box.get(id);
    if (current is! Map) return;
    await box.put(id, {
      ...current,
      'finished': _status(current) != _ReadingStatus.finished,
    });
    if (mounted) setState(() {});
  }

  Widget _bookTile(Box<dynamic> box, Map<String, dynamic> book, bool grid) {
    final title = _title(book);
    final status = _status(book);
    final progress = status == _ReadingStatus.finished ? 1.0 : _progress(book);
    final menu = PopupMenuButton<bool>(
      tooltip: 'Opções de $title',
      onSelected: (remove) => _bookAction(box, book, remove),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: false,
          child: Text(
            status == _ReadingStatus.finished
                ? 'Desmarcar como lido'
                : 'Marcar como lido',
          ),
        ),
        const PopupMenuItem(value: true, child: Text('Remover')),
      ],
    );
    final description = '${status.label} · ${(progress * 100).round()}%';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: grid
          ? InkWell(
              onTap: () => _openBook(box, book),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _BookCover(bytes: book['cover'] as Uint8List?),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: Material(
                            color: Theme.of(context).colorScheme.surface,
                            shape: const CircleBorder(),
                            child: menu,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    value: progress,
                    semanticsLabel: description,
                  ),
                ],
              ),
            )
          : ListTile(
              leading: SizedBox(
                width: 40,
                height: 56,
                child: _BookCover(bytes: book['cover'] as Uint8List?),
              ),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(description),
              onTap: () => _openBook(box, book),
              trailing: menu,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leitura')),
      body: FutureBuilder<Box<dynamic>>(
        future: _boxFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Não foi possível abrir a biblioteca neste dispositivo.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final box = snapshot.data!;
          final grid = box.get(_layoutKey) != 'list';
          final books =
              box.values
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .where((book) => _filter == null || _status(book) == _filter)
                  .toList()
                ..sort(
                  (a, b) => (b['addedAt'] as String? ?? '').compareTo(
                    a['addedAt'] as String? ?? '',
                  ),
                );

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton.icon(
                            onPressed: _importing ? null : _importBook,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Importar EPUB'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/paginometro'),
                            icon: const Icon(Icons.speed_outlined),
                            label: const Text('Paginômetro'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/leitura/capitulos'),
                            icon: const Icon(Icons.format_list_numbered),
                            label: const Text('Capítulos e volumes'),
                          ),
                        ],
                      ),
                      if (_importing) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(
                          semanticsLabel: 'Importando EPUB',
                        ),
                      ],
                      if (_error case final error?) ...[
                        const SizedBox(height: 8),
                        Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        selected: {grid},
                        segments: const [
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.grid_view),
                            label: Text('Grade'),
                          ),
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.view_list),
                            label: Text('Lista'),
                          ),
                        ],
                        onSelectionChanged: (selection) async {
                          await box.put(
                            _layoutKey,
                            selection.single ? 'grid' : 'list',
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final status in [null, ..._ReadingStatus.values])
                            ChoiceChip(
                              label: Text(status?.filterLabel ?? 'Todos'),
                              selected: _filter == status,
                              onSelected: (_) =>
                                  setState(() => _filter = status),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: books.isEmpty
                    ? SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            _filter == null
                                ? 'Importe um EPUB para começar sua biblioteca digital.'
                                : 'Nenhum livro neste filtro.',
                          ),
                        ),
                      )
                    : grid
                    ? SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 180,
                              mainAxisExtent: 208,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], true),
                      )
                    : SliverList.builder(
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], false),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

int? _parseReaderHexColor(String value) {
  final normalized = value.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}
  unread('A ler', 'A ler'),
  reading('Lendo', 'Lendo'),
  finished('Lido', 'Lidos');

  const _ReadingStatus(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

double _progress(Map book) =>
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

_ReadingStatus _status(Map book) {
  final progress = _progress(book);
  if (book['finished'] == true || (book['finished'] == null && progress == 1)) {
    return _ReadingStatus.finished;
  }
  if (progress > 0 || (book['cfi'] as String?)?.isNotEmpty == true) {
    return _ReadingStatus.reading;
  }
  return _ReadingStatus.unread;
}

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;

Uint8List _bookBytes(List bytes) =>
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

class _BookCover extends StatelessWidget {
  const _BookCover({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.menu_book, color: colors.onSurfaceVariant),
      ),
    );
    final cover = bytes;
    if (cover == null || cover.isEmpty) return placeholder;
    return Image.memory(
      cover,
      fit: BoxFit.contain,
      cacheWidth: 360,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({
    super.key,
    required this.book,
    required this.box,
    @visibleForTesting this.readerViewOverride,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;

  /// Permite testar os controles sem inicializar o WebView nativo.
  @visibleForTesting
  final Widget? readerViewOverride;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage> {
  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  late final EpubController _controller = EpubController();
  final FlutterTts _tts = FlutterTts();
  bool _failed = false;
  bool _controlsVisible = true;
  bool _settingsLoaded = false;
  bool _locationReady = false;
  EpubReaderPreferences _preferences = const EpubReaderPreferences();
  EpubLocation? _currentLocation;
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  DateTime? _readingSessionStartedAt;
  double? _readingSessionStartProgress;
  int _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 0.8;
  double _pageMargin = 8;
  double _verticalPageMargin = 12;
  double _screenBrightness = 0.5;
  bool _brightnessChanged = false;
  bool _ttsSpeaking = false;
  bool _ttsStopRequested = false;
  String? _spokenWord;
  String _fontFamily = 'Georgia';
  String _readingTheme = 'light';
  String _alignment = 'left';

  String get _settingsKey => 'epub_reader_settings_${widget.book['id']}';

  bool get _supportsAndroidReaderControls =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw != null) {
      try {
        final values = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _preferences = EpubReaderPreferences.fromJson(values);
        _fontSize = _preferences.fontSize.clamp(14, 40).toInt();
        _lineHeight = _preferences.lineHeight.clamp(1.0, 2.5).toDouble();
        _paragraphSpacing = _preferences.paragraphSpacing
            .clamp(0, 3)
            .toDouble();
        _pageMargin = _preferences.pageMargin.clamp(0, 40).toDouble();
        _verticalPageMargin = _preferences.verticalPageMargin.clamp(0, 32).toDouble();
        _fontFamily = _fontFamilies.containsKey(_preferences.fontFamily)
            ? _preferences.fontFamily
            : 'Georgia';
        _readingTheme = _preferences.theme.name;
        _alignment = _preferences.alignment.name;
      } catch (_) {
        // Preferências antigas/inválidas não devem impedir a abertura do livro.
      }
    }
    _settingsLoaded = true;
    _screenBrightness = _preferences.screenBrightness;
    if (mounted) setState(() {});
    _applyDisplaySettings();
    await _syncVolumePageTurning();
    await _applySavedBrightness();
    if (!kIsWeb &&
        _preferences.orientationLock == EpubReaderOrientationLock.current &&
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
    final prefs = await SharedPreferences.getInstance();
    _preferences = _preferences.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      pageMargin: _pageMargin,
      verticalPageMargin: _verticalPageMargin,
      fontFamily: _fontFamily,
      theme: EpubReaderTheme.values.byName(_readingTheme),
      alignment: EpubReaderAlignment.values.byName(_alignment),
    );
    await prefs.setString(_settingsKey, _preferences.encode());
  }

  Future<void> _updatePreferences(EpubReaderPreferences next) async {
    if (!mounted) return;
    setState(() {
      _preferences = next;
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
    _applyDisplaySettings();
    await _persistSettings();
    await _syncVolumePageTurning();
  }

  Future<void> _syncVolumePageTurning() async {
    if (!_supportsAndroidReaderControls) return;
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'setVolumePageTurningEnabled',
        {
          'enabled':
              _preferences.volumePageTurning &&
              _preferences.flow == EpubReaderFlow.paginated,
        },
      );
    } on PlatformException {
      // Older Android builds keep standard system volume behavior.
    } on MissingPluginException {
      // The reader remains usable on platforms without the native bridge.
    }
  }

  Future<void> _applySavedBrightness() async {
    if (!_supportsAndroidReaderControls ||
        !_preferences.screenBrightnessEnabled) {
      return;
    }
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'setApplicationBrightness',
        {'brightness': _preferences.screenBrightness},
      );
      _brightnessChanged = true;
    } on PlatformException {
      // Keep the saved preference; the native window may reject the request.
    } on MissingPluginException {
      // Older builds do not expose the Android bridge.
    }
  }

  Future<void> _resetApplicationBrightness() async {
    if (!_supportsAndroidReaderControls || !_brightnessChanged) return;
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'resetApplicationBrightness',
      );
    } on PlatformException {
      // The Activity also restores its original value when it is destroyed.
    } on MissingPluginException {
      // No native bridge is available.
    } finally {
      _brightnessChanged = false;
    }
  }

  Future<void> _setApplicationBrightness(double value) async {
    if (!_supportsAndroidReaderControls) return;
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'setApplicationBrightness',
        {'brightness': value},
      );
      _brightnessChanged = true;
      if (mounted) {
        await _updatePreferences(
          _preferences.copyWith(
            screenBrightness: value,
            screenBrightnessEnabled: true,
          ),
        );
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível ajustar o brilho neste aparelho.'),
          ),
        );
      }
    } on MissingPluginException {
      // No native brightness support on this platform.
    }
  }

  Future<void> _stopTtsSafely() async {
    try {
      await _tts.stop();
    } on MissingPluginException {
      // Widget tests and unsupported platforms may not register a TTS engine.
    } catch (_) {
      // Stopping speech must never prevent closing or navigating the reader.
    }
  }

  Future<void> _chooseTtsVoice() async {
    try {
      final rawVoices = await _tts.getVoices;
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
                    name == _preferences.ttsVoiceName &&
                    locale == _preferences.ttsVoiceLocale;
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
      await _tts.setVoice({'name': name, 'locale': locale});
      await _updatePreferences(
        _preferences.copyWith(ttsVoiceName: name, ttsVoiceLocale: locale),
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

  Future<void> _startOrStopTts() async {
    if (_ttsSpeaking) {
      _ttsStopRequested = true;
      await _stopTtsSafely();
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
      return;
    }
    try {
      final extracted = await _controller.extractCurrentPageText();
      final text = extracted.text?.trim() ?? '';
      if (text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível extrair o texto desta página.'),
            ),
          );
        }
        return;
      }
      _ttsStopRequested = false;
      final voiceName = _preferences.ttsVoiceName;
      final voiceLocale = _preferences.ttsVoiceLocale;
      if (voiceName != null && voiceLocale != null) {
        await _tts.setVoice({'name': voiceName, 'locale': voiceLocale});
      }
      await _tts.setSpeechRate(_preferences.speechRate);
      await _tts.awaitSpeakCompletion(true);
      if (mounted) {
        setState(() {
          _ttsSpeaking = true;
          _spokenWord = 'Preparando leitura…';
        });
      }
      const maxChunkLength = 3500;
      var offset = 0;
      while (offset < text.length && !_ttsStopRequested) {
        var end = (offset + maxChunkLength).clamp(0, text.length).toInt();
        if (end < text.length) {
          final boundary = text.lastIndexOf(RegExp(r'\s'), end);
          if (boundary > offset + 500) {
            end = boundary;
          }
        }
        await _tts.speak(text.substring(offset, end));
        offset = end;
      }
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A leitura em voz alta não está disponível neste dispositivo.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _handleReaderPlatformCall(MethodCall call) async {
    if (call.method != 'volumeKey' ||
        !_preferences.volumePageTurning ||
        _preferences.flow != EpubReaderFlow.paginated ||
        _failed) {
      return;
    }
    if (call.arguments == 'next') {
      _controller.next();
    } else if (call.arguments == 'previous') {
      _controller.prev();
    }
  }

  Future<void> _applyPreset(EpubReaderPreset preset) =>
      _updatePreferences(_preferences.applyPreset(preset));

  Future<void> _setFlow(EpubReaderFlow flow) async {
    await _updatePreferences(_preferences.copyWith(flow: flow));
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    if (kIsWeb) return;
    final orientation = MediaQuery.orientationOf(context);
    await _updatePreferences(_preferences.copyWith(orientationLock: lock));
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

  Color get _backgroundColor {
    if (_preferences.useSystemTheme) {
      return Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF171717)
          : const Color(0xFFFAF8F1);
    }
    return switch (_readingTheme) {
      'dark' => const Color(0xFF171717),
      'amoled' => const Color(0xFF000000),
      'sepia' => const Color(0xFFF1E6CE),
      'green' => const Color(0xFFEAF0E2),
      _ => const Color(0xFFFAF8F1),
    };
  }

  Color get _foregroundColor {
    if (_preferences.useSystemTheme) {
      return Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFE8E5DE)
          : const Color(0xFF292821);
    }
    return switch (_readingTheme) {
      'dark' => const Color(0xFFE8E5DE),
      'amoled' => const Color(0xFFF4F4F4),
      'sepia' => const Color(0xFF493B2B),
      'green' => const Color(0xFF293629),
      _ => const Color(0xFF292821),
    };
  }

  String _cssColor(Color color) =>
      '#${(color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';

  EpubTheme _buildTheme() {
    final css = <String, Map<String, String>>{
      'html, body': {
        'background': _cssColor(_backgroundColor),
        'color': _cssColor(_foregroundColor),
      },
    };
    if (!_preferences.respectPublisherStyles) {
      css.addAll({
        'html, body': {
          'background': _cssColor(_backgroundColor),
          'color': _cssColor(_foregroundColor),
          'font-family': '${_fontFamilies[_fontFamily]} !important',
          'line-height': '$_lineHeight !important',
          'padding-left': '${_pageMargin}px !important',
          'padding-right': '${_pageMargin}px !important',
          'padding-top': '${_verticalPageMargin}px !important',
          'padding-bottom': '${_verticalPageMargin}px !important',
        },
        'p': {
          'font-family': _fontFamilies[_fontFamily]!,
          'line-height': _lineHeight.toString(),
          'margin-bottom': '${_paragraphSpacing}em !important',
          'text-align':
              '${_alignment == 'justify' ? 'justify' : 'left'} !important',
        },
        'li, blockquote': {
          'font-family': _fontFamilies[_fontFamily]!,
          'line-height': _lineHeight.toString(),
        },
      });
    }
    return EpubTheme.custom(
      backgroundDecoration: BoxDecoration(color: _backgroundColor),
      foregroundColor: _foregroundColor,
      customCss: css,
    );
  }

  void _applyDisplaySettings() {
    if (!_settingsLoaded || widget.readerViewOverride != null) return;
    try {
      _controller.setFontSize(fontSize: _fontSize.toDouble());
      _controller.setFlow(
        flow: _preferences.flow == EpubReaderFlow.scrolled
            ? EpubFlow.scrolled
            : EpubFlow.paginated,
      );
      _controller.updateTheme(theme: _buildTheme());
    } catch (_) {
      // The updated displaySettings are also passed when EpubViewer rebuilds.
      // Ignore bridge calls made before the underlying WebView is ready.
    }
  }

  Future<void> _resetSettings() async {
    await _resetApplicationBrightness();
    await _updatePreferences(
      const EpubReaderPreferences().copyWith(
        customThemes: _preferences.customThemes,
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

            Widget sliderControl({
              required String label,
              required String value,
              required double current,
              required double min,
              required double max,
              required int divisions,
              required ValueChanged<double> onChanged,
            }) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text(label), Text(value)],
                ),
                Slider(
                  value: current.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  divisions: divisions,
                  onChanged: onChanged,
                ),
              ],
            );

            Widget fontTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Família tipográfica'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _fontFamilies.keys
                      .map(
                        (name) => ChoiceChip(
                          label: Text(
                            'Aa  $name',
                            style: TextStyle(fontFamily: _fontFamilies[name]),
                          ),
                          selected: _fontFamily == name,
                          onSelected: (_) => update(
                            () => _updatePreferences(
                              _preferences.copyWith(
                                fontFamily: name,
                                preset: EpubReaderPreset.custom,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                sliderControl(
                  label: 'Tamanho da fonte',
                  value: '$_fontSize px',
                  current: _fontSize.toDouble(),
                  min: 14,
                  max: 40,
                  divisions: 26,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        fontSize: v.round(),
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                sliderControl(
                  label: 'Espaçamento entre linhas',
                  value: _lineHeight.toStringAsFixed(1),
                  current: _lineHeight,
                  min: 1,
                  max: 2.5,
                  divisions: 15,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        lineHeight: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                sliderControl(
                  label: 'Espaçamento entre parágrafos',
                  value: '${_paragraphSpacing.toStringAsFixed(1)} em',
                  current: _paragraphSpacing,
                  min: 0,
                  max: 3,
                  divisions: 30,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        paragraphSpacing: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Prévia: ajuste a tipografia para encontrar uma leitura confortável.',
                    style: TextStyle(
                      color: _foregroundColor,
                      fontFamily: _fontFamilies[_fontFamily],
                      fontSize: _fontSize.toDouble(),
                      height: _lineHeight,
                    ),
                  ),
                ),
              ],
            );

            Widget layoutTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Cor da página'),
                Wrap(
                  spacing: 8,
                  children: [
                    _themeChoice(
                      'Branco',
                      'light',
                      const Color(0xFFFAF8F1),
                      const Color(0xFF292821),
                      (fn) => update(() async {
                        fn();
                        _applyDisplaySettings();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Creme / Sépia',
                      'sepia',
                      const Color(0xFFF1E6CE),
                      const Color(0xFF493B2B),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Verde-claro',
                      'green',
                      const Color(0xFFEAF0E2),
                      const Color(0xFF293629),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Preto',
                      'dark',
                      const Color(0xFF171717),
                      const Color(0xFFE8E5DE),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'AMOLED',
                      'amoled',
                      const Color(0xFF000000),
                      const Color(0xFFF4F4F4),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Acompanhar tema do sistema'),
                  value: _preferences.useSystemTheme,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(useSystemTheme: v),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Respeitar a formatação original do EPUB'),
                  subtitle: const Text(
                    'Mantém as fontes, margens e alinhamento definidos pelo editor do livro.',
                  ),
                  value: _preferences.respectPublisherStyles,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(respectPublisherStyles: v),
                    ),
                  ),
                ),
                const Divider(),
                const Text('Modo de leitura'),
                SegmentedButton<EpubReaderFlow>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderFlow.paginated,
                      icon: Icon(Icons.menu_book),
                      label: Text('Páginas'),
                    ),
                    ButtonSegment(
                      value: EpubReaderFlow.scrolled,
                      icon: Icon(Icons.swap_vert),
                      label: Text('Rolagem'),
                    ),
                  ],
                  selected: {_preferences.flow},
                  onSelectionChanged: (v) => update(() => _setFlow(v.first)),
                ),
                if (_preferences.flow == EpubReaderFlow.scrolled)
                  const Text(
                    'A navegação por capítulos pode apresentar limitações nesta engine durante a rolagem contínua.',
                  ),
                const SizedBox(height: 12),
                const Text('Margens'),
                SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: 4, label: Text('Pequenas')),
                    ButtonSegment(value: 12, label: Text('Médias')),
                    ButtonSegment(value: 24, label: Text('Grandes')),
                  ],
                  selected: {
                    _pageMargin < 8
                        ? 4.0
                        : _pageMargin < 18
                        ? 12.0
                        : 24.0,
                  },
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        pageMargin: v.first,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                sliderControl(
                  label: 'Margens verticais',
                  value: '${_verticalPageMargin.round()} px',
                  current: _verticalPageMargin,
                  min: 0,
                  max: 32,
                  divisions: 16,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        verticalPageMargin: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Alinhamento'),
                SegmentedButton<EpubReaderAlignment>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderAlignment.left,
                      icon: Icon(Icons.format_align_left),
                      label: Text('Esquerda'),
                    ),
                    ButtonSegment(
                      value: EpubReaderAlignment.justify,
                      icon: Icon(Icons.format_align_justify),
                      label: Text('Justificado'),
                    ),
                  ],
                  selected: {_preferences.alignment},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        alignment: v.first,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Orientação da tela'),
                SegmentedButton<EpubReaderOrientationLock>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderOrientationLock.system,
                      label: Text('Sistema'),
                    ),
                    ButtonSegment(
                      value: EpubReaderOrientationLock.current,
                      label: Text('Travar atual'),
                    ),
                  ],
                  selected: {_preferences.orientationLock},
                  onSelectionChanged: kIsWeb
                      ? null
                      : (v) => update(() => _setOrientationLock(v.first)),
                ),
                if (kIsWeb)
                  const Text(
                    'O bloqueio de orientação depende do suporte do navegador e não está disponível nesta versão Web.',
                  ),
              ],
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
                        _preferences.preset == item.$1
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
                      preferences: _preferences.copyWith(
                        customThemes: const [],
                      ),
                    );
                    await update(
                      () => _updatePreferences(
                        _preferences.copyWith(
                          customThemes: [..._preferences.customThemes, theme],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Salvar configuração como tema'),
                ),
                if (_preferences.customThemes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Meus temas'),
                  for (final theme in _preferences.customThemes)
                    Card(
                      child: ListTile(
                        title: Text(theme.name),
                        subtitle: Text(
                          '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
                        ),
                        onTap: () => update(
                          () => _updatePreferences(
                            theme.preferences.copyWith(
                              customThemes: _preferences.customThemes,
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
                              if (_hasDuplicateThemeName(name, excludingId: theme.id)) {
                                _showThemeNameConflict();
                                return;
                              }
                              final items = _preferences.customThemes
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
                                  _preferences.copyWith(customThemes: items),
                                ),
                              );
                            } else if (action == 'delete') {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Excluir tema?'),
                                  content: Text('O tema \"${theme.name}\" será removido.'),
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
                              await update(
                                () => _updatePreferences(
                                  _preferences.copyWith(
                                    customThemes: _preferences.customThemes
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
              ],
            );

            Widget moreTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Régua de leitura'),
                  subtitle: const Text(
                    'Sobreposição visual disponível apenas no Android nesta versão.',
                  ),
                  value: _preferences.rulerEnabled && !kIsWeb,
                  onChanged: kIsWeb
                      ? null
                      : (v) => update(
                          () => _updatePreferences(
                            _preferences.copyWith(rulerEnabled: v),
                          ),
                        ),
                ),
                if (!kIsWeb && _preferences.rulerEnabled) ...[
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
                          selected: _preferences.rulerColor == option.$2,
                          onSelected: (_) => update(
                            () => _updatePreferences(
                              _preferences.copyWith(rulerColor: option.$2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  sliderControl(
                    label: 'Opacidade da régua',
                    value: '${(_preferences.rulerOpacity * 100).round()}%',
                    current: _preferences.rulerOpacity,
                    min: 0.05,
                    max: 0.8,
                    divisions: 15,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _preferences.copyWith(rulerOpacity: v),
                      ),
                    ),
                  ),
                  sliderControl(
                    label: 'Altura da régua',
                    value: '${_preferences.rulerHeight.round()} px',
                    current: _preferences.rulerHeight,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _preferences.copyWith(rulerHeight: v),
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
                  selected: {_preferences.progressDisplay},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(progressDisplay: v.first),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar relógio'),
                  value: _preferences.showClock,
                  onChanged: (v) => update(
                    () =>
                        _updatePreferences(_preferences.copyWith(showClock: v)),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ações ao selecionar texto'),
                  value: _preferences.annotationSelectionMenu,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(annotationSelectionMenu: v),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Leitura em voz alta'),
                  subtitle: const Text(
                    'Lê o texto extraído da página atual e acompanha a palavra falada no indicador. Avance para a próxima página e inicie novamente.',
                  ),
                  trailing: IconButton.filledTonal(
                    tooltip: _ttsSpeaking
                        ? 'Parar leitura'
                        : 'Ler página atual',
                    onPressed: _failed ? null : _startOrStopTts,
                    icon: Icon(_ttsSpeaking ? Icons.stop : Icons.play_arrow),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Velocidade da leitura em voz alta'),
                  subtitle: Text(
                    '${(_preferences.speechRate * 100).round()}% da escala do motor de voz',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Voz utilizada'),
                  subtitle: Text(
                    _preferences.ttsVoiceName == null
                        ? 'Voz padrão do aparelho'
                        : '${_preferences.ttsVoiceName} · ${_preferences.ttsVoiceLocale ?? ''}',
                  ),
                  trailing: const Icon(Icons.record_voice_over_outlined),
                  onTap: _chooseTtsVoice,
                ),
                Slider(
                  value: _preferences.speechRate.clamp(0.25, 1.0),
                  min: 0.25,
                  max: 1.0,
                  divisions: 15,
                  label: '${(_preferences.speechRate * 100).round()}%',
                  onChanged: (value) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(speechRate: value),
                    ),
                  ),
                ),
                if (!kIsWeb)
                  SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Botões de volume viram páginas'),
                  subtitle: Text(
                    _preferences.flow == EpubReaderFlow.paginated
                        ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                        : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
                  ),
                  value: _preferences.volumePageTurning,
                  onChanged: _preferences.flow != EpubReaderFlow.paginated
                      ? null
                      : (enabled) => update(
                          () => _updatePreferences(
                            _preferences.copyWith(volumePageTurning: enabled),
                          ),
                        ),
                ),
                if (!kIsWeb) ...[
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
                if (!kIsWeb)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.auto_awesome_motion_outlined),
                    title: const Text('Animação de encaixe Android'),
                    subtitle: const Text(
                      'Usa a animação nativa de snap da engine. Experimental: a engine documenta possível falha no callback de progresso enquanto a animação está ativa.',
                    ),
                    value: _preferences.pageAnimation,
                    onChanged: (enabled) => update(
                      () => _updatePreferences(
                        _preferences.copyWith(pageAnimation: enabled),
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
    return _preferences.customThemes.any(
      (theme) => theme.id != excludingId &&
          theme.name.trim().toLowerCase() == normalized,
    );
  }

  void _showThemeNameConflict() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Já existe um tema com esse nome.')),
    );
  }

  Future<String?> _askThemeName({String initialValue = ''}) async {
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(initialValue.isEmpty ? 'Novo tema' : 'Renomear tema'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 32,
          decoration: const InputDecoration(labelText: 'Nome do tema'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Widget _themeChoice(
    String label,
    String value,
    Color background,
    Color foreground,
    Future<void> Function(VoidCallback) change,
    StateSetter setSheetState,
  ) {
    final selected = _readingTheme == value;
    return ChoiceChip(
      selected: selected,
      avatar: CircleAvatar(
        backgroundColor: background,
        child: Icon(Icons.text_fields, size: 14, color: foreground),
      ),
      label: Text(label),
      onSelected: (_) async {
        await change(() => _readingTheme = value);
        setSheetState(() {});
      },
    );
  }

  Future<void> _addBookmark() async {
    try {
      final location = await _controller.getCurrentLocation();
      final id = widget.book['id'] as String;
      final current = widget.box.get(id);
      if (current is! Map) return;
      final bookmarks = (current['bookmarks'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (bookmarks.any((item) => item['cfi'] == location.startCfi)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Esta posição já está marcada.')),
          );
        }
        return;
      }
      bookmarks.add({
        'cfi': location.startCfi,
        'progress': location.progress,
        'createdAt': DateTime.now().toIso8601String(),
      });
      await widget.box.put(id, {
        ...Map<String, dynamic>.from(current),
        'bookmarks': bookmarks,
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Marcador salvo.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar o marcador.')),
        );
      }
    }
  }

  Future<void> _showBookmarks() async {
    final current = widget.box.get(widget.book['id']);
    final bookmarks = current is Map
        ? (current['bookmarks'] as List? ?? const [])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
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
                              _controller.display(cfi: item['cfi'] as String);
                            },
                            trailing: IconButton(
                              tooltip: 'Excluir marcador',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final id = widget.book['id'] as String;
                                final value = widget.box.get(id);
                                if (value is! Map) return;
                                final next =
                                    (value['bookmarks'] as List? ?? const [])
                                        .whereType<Map>()
                                        .where(
                                          (entry) =>
                                              entry['cfi'] != item['cfi'],
                                        )
                                        .toList();
                                await widget.box.put(id, {
                                  ...Map<String, dynamic>.from(value),
                                  'bookmarks': next,
                                });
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

    final bookId = widget.book['id'] as String;
    final cfi = annotation['cfi'];
    final current = widget.box.get(bookId);
    if (current is Map) {
      final updated = (current['annotations'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .map((item) {
            if (item['cfi'] == cfi) {
              item['note'] = controller.text.trim();
            }
            return item;
          })
          .toList();
      await widget.box.put(bookId, {
        ...Map<String, dynamic>.from(current),
        'annotations': updated,
      });
      annotation['note'] = controller.text.trim();
    }
    controller.dispose();
    return true;
  }

  Future<void> _showAnnotations() async {
    final bookId = widget.book['id'] as String;
    final current = widget.box.get(bookId);
    final annotations = current is Map
        ? (current['annotations'] as List? ?? const [])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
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
                                        _controller.display(cfi: cfi);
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
                                          if (isUnderline) {
                                            _controller.removeUnderline(
                                              cfi: cfi,
                                            );
                                          } else {
                                            _controller.removeHighlight(
                                              cfi: cfi,
                                            );
                                          }
                                        }
                                        final latest = widget.box.get(bookId);
                                        if (latest is Map) {
                                          final remaining =
                                              (latest['annotations'] as List? ??
                                                      const [])
                                                  .whereType<Map>()
                                                  .where(
                                                    (entry) =>
                                                        entry['cfi'] != cfi,
                                                  )
                                                  .toList();
                                          await widget.box.put(bookId, {
                                            ...Map<String, dynamic>.from(
                                              latest,
                                            ),
                                            'annotations': remaining,
                                          });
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
              _controller.display(cfi: chapter.href);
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
                                final found = await _controller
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
                      final found = await _controller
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
                          _controller.display(cfi: results[index].cfi);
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
      if (underline) {
        _controller.addUnderline(cfi: cfi);
      } else {
        _controller.addHighlight(cfi: cfi, color: Color(color));
      }
      final id = widget.book['id'] as String;
      final current = widget.box.get(id);
      if (current is Map) {
        final annotations = (current['annotations'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        annotations.removeWhere((item) => item['cfi'] == cfi);
        annotations.add({
          'cfi': cfi,
          'text': selection.selectedText,
          'note': '',
          'type': underline ? 'underline' : 'highlight',
          'color': color,
          'createdAt': DateTime.now().toIso8601String(),
        });
        await widget.box.put(id, {
          ...Map<String, dynamic>.from(current),
          'annotations': annotations,
        });
      }
      _controller.clearSelection();
      if (mounted) setState(() => _selectedText = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a anotação.')),
        );
      }
    }
  }

  Future<void> _restoreAnnotations() async {
    final current = widget.box.get(widget.book['id']);
    if (current is! Map) return;
    final annotations = (current['annotations'] as List? ?? const [])
        .whereType<Map>();
    for (final annotation in annotations) {
      final cfi = annotation['cfi'];
      if (cfi is! String || cfi.isEmpty) continue;
      if (annotation['type'] == 'underline') {
        _controller.addUnderline(cfi: cfi);
      } else {
        final color = (annotation['color'] as num?)?.toInt() ?? 0xFFFFE082;
        _controller.addHighlight(cfi: cfi, color: Color(color));
      }
    }
  }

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

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted || !_preferences.annotationSelectionMenu) return;
    setState(() => _selectedText = selection);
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
                PopupMenuItem(
                  value: 0xFFFFE082,
                  child: Text('Amarelo'),
                ),
                PopupMenuItem(
                  value: 0xFFA5D6A7,
                  child: Text('Verde'),
                ),
                PopupMenuItem(
                  value: 0xFF90CAF9,
                  child: Text('Azul'),
                ),
                PopupMenuItem(
                  value: 0xFFF48FB1,
                  child: Text('Rosa'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text('Destacar'),
              ),
            ),
            TextButton(
              onPressed: _copySelectedText,
              child: const Text('Copiar'),
            ),
            TextButton(
              onPressed: _shareSelectedText,
              child: const Text('Compartilhar'),
            ),
            TextButton(
              onPressed: () => _saveAnnotation(underline: true),
              child: const Text('Sublinhar'),
            ),
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }

  void _onRelocated(EpubLocation location) {
    if (_ttsSpeaking) {
      _ttsStopRequested = true;
      unawaited(_stopTtsSafely());
      _ttsSpeaking = false;
      _spokenWord = null;
    }
    final previousProgress = _currentLocation?.progress;
    if (previousProgress != null && location.progress < previousProgress) {
      _readingSessionStartedAt = DateTime.now();
      _readingSessionStartProgress = location.progress;
    } else {
      _readingSessionStartedAt ??= DateTime.now();
      _readingSessionStartProgress ??= location.progress;
    }
    if (mounted) setState(() => _currentLocation = location);
    unawaited(_savePosition(location));
  }

  String? get _estimatedRemainingLabel {
    final current = _currentLocation?.progress;
    final startedAt = _readingSessionStartedAt;
    final startProgress = _readingSessionStartProgress;
    if (current == null || startedAt == null || startProgress == null) {
      return null;
    }
    final advanced = current - startProgress;
    final elapsed = DateTime.now().difference(startedAt);
    if (advanced < 0.002 || elapsed.inSeconds < 30 || current >= 1) {
      return null;
    }
    final remainingSeconds = (elapsed.inSeconds * (1 - current) / advanced)
        .round();
    if (remainingSeconds <= 0 || remainingSeconds > 60 * 60 * 24 * 30) {
      return null;
    }
    final duration = Duration(seconds: remainingSeconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '~${hours}h ${minutes}min restantes';
    return '~${duration.inMinutes} min restantes';
  }

  Future<void> _savePosition(EpubLocation location) async {
    final id = widget.book['id'] as String;
    final current = widget.box.get(id);
    if (current is! Map) return;
    await widget.box.put(id, <String, dynamic>{
      ...Map<String, dynamic>.from(current),
      'cfi': location.startCfi,
      'progress': location.progress,
    });
  }

  @override
  void initState() {
    super.initState();
    _readerPlatformChannel.setMethodCallHandler(_handleReaderPlatformCall);
    _tts.setStartHandler(() {
      if (mounted) {
        setState(() => _ttsSpeaking = true);
      }
    });
    _tts.setProgressHandler((text, startOffset, endOffset, word) {
      if (mounted) {
        setState(() => _spokenWord = word);
      }
    });
    _tts.setCompletionHandler(() {
      if (mounted && !_ttsStopRequested) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    });
    _tts.setErrorHandler((message) {
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    });
    unawaited(_loadSettings());
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _preferences.showClock) {
        setState(() => _clockNow = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    unawaited(_stopTtsSafely());
    _readerPlatformChannel.setMethodCallHandler(null);
    if (!kIsWeb) {
      unawaited(
        _readerPlatformChannel.invokeMethod<void>(
          'setVolumePageTurningEnabled',
          {'enabled': false},
        ),
      );
      if (_brightnessChanged) {
        unawaited(
          _readerPlatformChannel.invokeMethod<void>(
            'resetApplicationBrightness',
          ),
        );
      }
    }
    if (!kIsWeb &&
        _preferences.orientationLock == EpubReaderOrientationLock.current) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    super.dispose();
  }

  String get _clockLabel =>
      '${_clockNow.hour.toString().padLeft(2, '0')}:${_clockNow.minute.toString().padLeft(2, '0')}';

  Widget _readerFooter() {
    final progress = (_currentLocation?.progress ?? _progress(widget.book))
        .clamp(0.0, 1.0);
    return Material(
      color: _backgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_ttsSpeaking && _spokenWord != null)
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Lendo: $_spokenWord',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (_preferences.progressDisplay !=
                  EpubReaderProgressDisplay.hidden)
                LinearProgressIndicator(
                  value: _locationReady ? progress : null,
                  minHeight: 2,
                  color: _foregroundColor,
                  backgroundColor: _foregroundColor.withValues(alpha: 0.12),
                ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: _failed ? null : _controller.prev,
                    icon: Icon(Icons.chevron_left, color: _foregroundColor),
                  ),
                  Expanded(
                    child: Text(
                      switch (_preferences.progressDisplay) {
                        EpubReaderProgressDisplay.hidden => '',
                        EpubReaderProgressDisplay.timeRemaining =>
                          _estimatedRemainingLabel ?? 'Calculando ritmo…',
                        EpubReaderProgressDisplay.location =>
                          _locationReady
                              ? '${(progress * 100).round()}% lido'
                              : 'Calculando progresso…',
                      },
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _foregroundColor, fontSize: 12),
                    ),
                  ),
                  if (_currentLocation?.chapterPage != null &&
                      _currentLocation?.chapterTotalPages != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${_currentLocation!.chapterPage}/${_currentLocation!.chapterTotalPages}',
                        semanticsLabel:
                            'Página ${_currentLocation!.chapterPage} de ${_currentLocation!.chapterTotalPages} do capítulo',
                        style: TextStyle(color: _foregroundColor, fontSize: 11),
                      ),
                    ),
                  if (_preferences.showClock)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        _clockLabel,
                        style: TextStyle(color: _foregroundColor, fontSize: 12),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Próxima página',
                    onPressed: _failed ? null : _controller.next,
                    icon: Icon(Icons.chevron_right, color: _foregroundColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bookBytes(widget.book['bytes'] as List);
    final cfi = widget.book['cfi'] as String?;

    final reader =
        widget.readerViewOverride ??
        EpubViewer(
          epubController: _controller,
          epubSource: EpubSource.fromData(bytes),
          initialCfi: cfi,
          displaySettings: EpubDisplaySettings(
            flow: _preferences.flow == EpubReaderFlow.scrolled
                ? EpubFlow.scrolled
                : EpubFlow.paginated,
            snap: true,
            fontSize: _fontSize,
            theme: _buildTheme(),
            allowScriptedContent: false,
            useSnapAnimationAndroid:
                _preferences.pageAnimation && !kIsWeb,
          ),
          onEpubLoaded: () => unawaited(_restoreAnnotations()),
          onLocationLoaded: () {
            if (mounted) setState(() => _locationReady = true);
          },
          onChaptersLoaded: (chapters) {
            if (mounted) setState(() => _chapters = chapters);
          },
          onTextSelected: _onTextSelected,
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

    return Scaffold(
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
                  ],
                ),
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
            if (_preferences.rulerEnabled && !kIsWeb)
              Center(
                child: IgnorePointer(
                  child: Container(
                    height: _preferences.rulerHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Color(
                        _parseReaderHexColor(_preferences.rulerColor) ?? 0xFFF5D76E,
                      ).withValues(alpha: _preferences.rulerOpacity),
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
  }
}
).hasMatch(normalized)) return null;
  return int.tryParse('FF$normalized', radix: 16);
}

enum _ReadingStatus {
  unread('A ler', 'A ler'),
  reading('Lendo', 'Lendo'),
  finished('Lido', 'Lidos');

  const _ReadingStatus(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

double _progress(Map book) =>
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

_ReadingStatus _status(Map book) {
  final progress = _progress(book);
  if (book['finished'] == true || (book['finished'] == null && progress == 1)) {
    return _ReadingStatus.finished;
  }
  if (progress > 0 || (book['cfi'] as String?)?.isNotEmpty == true) {
    return _ReadingStatus.reading;
  }
  return _ReadingStatus.unread;
}

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;

Uint8List _bookBytes(List bytes) =>
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

class _BookCover extends StatelessWidget {
  const _BookCover({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.menu_book, color: colors.onSurfaceVariant),
      ),
    );
    final cover = bytes;
    if (cover == null || cover.isEmpty) return placeholder;
    return Image.memory(
      cover,
      fit: BoxFit.contain,
      cacheWidth: 360,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

class EpubReaderPage extends StatefulWidget {
  const EpubReaderPage({
    super.key,
    required this.book,
    required this.box,
    @visibleForTesting this.readerViewOverride,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> box;

  /// Permite testar os controles sem inicializar o WebView nativo.
  @visibleForTesting
  final Widget? readerViewOverride;

  @override
  State<EpubReaderPage> createState() => _EpubReaderPageState();
}

class _EpubReaderPageState extends State<EpubReaderPage> {
  static const _readerPlatformChannel = MethodChannel(
    'app.meuacervo/epub_reader',
  );
  late final EpubController _controller = EpubController();
  final FlutterTts _tts = FlutterTts();
  bool _failed = false;
  bool _controlsVisible = true;
  bool _settingsLoaded = false;
  bool _locationReady = false;
  EpubReaderPreferences _preferences = const EpubReaderPreferences();
  EpubLocation? _currentLocation;
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  DateTime? _readingSessionStartedAt;
  double? _readingSessionStartProgress;
  int _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 0.8;
  double _pageMargin = 8;
  double _verticalPageMargin = 12;
  double _screenBrightness = 0.5;
  bool _brightnessChanged = false;
  bool _ttsSpeaking = false;
  bool _ttsStopRequested = false;
  String? _spokenWord;
  String _fontFamily = 'Georgia';
  String _readingTheme = 'light';
  String _alignment = 'left';

  String get _settingsKey => 'epub_reader_settings_${widget.book['id']}';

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

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw != null) {
      try {
        final values = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _preferences = EpubReaderPreferences.fromJson(values);
        _fontSize = _preferences.fontSize.clamp(14, 40).toInt();
        _lineHeight = _preferences.lineHeight.clamp(1.0, 2.5).toDouble();
        _paragraphSpacing = _preferences.paragraphSpacing
            .clamp(0, 3)
            .toDouble();
        _pageMargin = _preferences.pageMargin.clamp(0, 40).toDouble();
        _verticalPageMargin = _preferences.verticalPageMargin.clamp(0, 32).toDouble();
        _fontFamily = _fontFamilies.containsKey(_preferences.fontFamily)
            ? _preferences.fontFamily
            : 'Georgia';
        _readingTheme = _preferences.theme.name;
        _alignment = _preferences.alignment.name;
      } catch (_) {
        // Preferências antigas/inválidas não devem impedir a abertura do livro.
      }
    }
    _settingsLoaded = true;
    _screenBrightness = _preferences.screenBrightness;
    if (mounted) setState(() {});
    _applyDisplaySettings();
    await _syncVolumePageTurning();
    if (!kIsWeb &&
        _preferences.orientationLock == EpubReaderOrientationLock.current &&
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
    final prefs = await SharedPreferences.getInstance();
    _preferences = _preferences.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      pageMargin: _pageMargin,
      verticalPageMargin: _verticalPageMargin,
      fontFamily: _fontFamily,
      theme: EpubReaderTheme.values.byName(_readingTheme),
      alignment: EpubReaderAlignment.values.byName(_alignment),
    );
    await prefs.setString(_settingsKey, _preferences.encode());
  }

  Future<void> _updatePreferences(EpubReaderPreferences next) async {
    if (!mounted) return;
    setState(() {
      _preferences = next;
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
    _applyDisplaySettings();
    await _persistSettings();
    await _syncVolumePageTurning();
  }

  Future<void> _syncVolumePageTurning() async {
    if (kIsWeb) return;
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'setVolumePageTurningEnabled',
        {
          'enabled':
              _preferences.volumePageTurning &&
              _preferences.flow == EpubReaderFlow.paginated,
        },
      );
    } on PlatformException {
      // Older Android builds keep standard system volume behavior.
    } on MissingPluginException {
      // The reader remains usable on platforms without the native bridge.
    }
  }

  Future<void> _setApplicationBrightness(double value) async {
    if (kIsWeb) return;
    try {
      await _readerPlatformChannel.invokeMethod<void>(
        'setApplicationBrightness',
        {'brightness': value},
      );
      _brightnessChanged = true;
      if (mounted) {
        await _updatePreferences(
          _preferences.copyWith(screenBrightness: value),
        );
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível ajustar o brilho neste aparelho.'),
          ),
        );
      }
    } on MissingPluginException {
      // No native brightness support on this platform.
    }
  }

  Future<void> _stopTtsSafely() async {
    try {
      await _tts.stop();
    } on MissingPluginException {
      // Widget tests and unsupported platforms may not register a TTS engine.
    } catch (_) {
      // Stopping speech must never prevent closing or navigating the reader.
    }
  }

  Future<void> _chooseTtsVoice() async {
    try {
      final rawVoices = await _tts.getVoices;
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
                    name == _preferences.ttsVoiceName &&
                    locale == _preferences.ttsVoiceLocale;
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
      await _tts.setVoice({'name': name, 'locale': locale});
      await _updatePreferences(
        _preferences.copyWith(ttsVoiceName: name, ttsVoiceLocale: locale),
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

  Future<void> _startOrStopTts() async {
    if (_ttsSpeaking) {
      _ttsStopRequested = true;
      await _stopTtsSafely();
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
      return;
    }
    try {
      final extracted = await _controller.extractCurrentPageText();
      final text = extracted.text?.trim() ?? '';
      if (text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível extrair o texto desta página.'),
            ),
          );
        }
        return;
      }
      _ttsStopRequested = false;
      final voiceName = _preferences.ttsVoiceName;
      final voiceLocale = _preferences.ttsVoiceLocale;
      if (voiceName != null && voiceLocale != null) {
        await _tts.setVoice({'name': voiceName, 'locale': voiceLocale});
      }
      await _tts.setSpeechRate(_preferences.speechRate);
      await _tts.awaitSpeakCompletion(true);
      if (mounted) {
        setState(() {
          _ttsSpeaking = true;
          _spokenWord = 'Preparando leitura…';
        });
      }
      const maxChunkLength = 3500;
      var offset = 0;
      while (offset < text.length && !_ttsStopRequested) {
        var end = (offset + maxChunkLength).clamp(0, text.length).toInt();
        if (end < text.length) {
          final boundary = text.lastIndexOf(RegExp(r'\s'), end);
          if (boundary > offset + 500) {
            end = boundary;
          }
        }
        await _tts.speak(text.substring(offset, end));
        offset = end;
      }
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A leitura em voz alta não está disponível neste dispositivo.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _handleReaderPlatformCall(MethodCall call) async {
    if (call.method != 'volumeKey' ||
        !_preferences.volumePageTurning ||
        _preferences.flow != EpubReaderFlow.paginated ||
        _failed) {
      return;
    }
    if (call.arguments == 'next') {
      _controller.next();
    } else if (call.arguments == 'previous') {
      _controller.prev();
    }
  }

  Future<void> _applyPreset(EpubReaderPreset preset) =>
      _updatePreferences(_preferences.applyPreset(preset));

  Future<void> _setFlow(EpubReaderFlow flow) async {
    await _updatePreferences(_preferences.copyWith(flow: flow));
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    if (kIsWeb) return;
    final orientation = MediaQuery.orientationOf(context);
    await _updatePreferences(_preferences.copyWith(orientationLock: lock));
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

  Color get _backgroundColor {
    if (_preferences.useSystemTheme) {
      return Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF171717)
          : const Color(0xFFFAF8F1);
    }
    return switch (_readingTheme) {
      'dark' => const Color(0xFF171717),
      'amoled' => const Color(0xFF000000),
      'sepia' => const Color(0xFFF1E6CE),
      'green' => const Color(0xFFEAF0E2),
      _ => const Color(0xFFFAF8F1),
    };
  }

  Color get _foregroundColor {
    if (_preferences.useSystemTheme) {
      return Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFE8E5DE)
          : const Color(0xFF292821);
    }
    return switch (_readingTheme) {
      'dark' => const Color(0xFFE8E5DE),
      'amoled' => const Color(0xFFF4F4F4),
      'sepia' => const Color(0xFF493B2B),
      'green' => const Color(0xFF293629),
      _ => const Color(0xFF292821),
    };
  }

  String _cssColor(Color color) =>
      '#${(color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';

  EpubTheme _buildTheme() {
    final css = <String, Map<String, String>>{
      'html, body': {
        'background': _cssColor(_backgroundColor),
        'color': _cssColor(_foregroundColor),
      },
    };
    if (!_preferences.respectPublisherStyles) {
      css.addAll({
        'html, body': {
          'background': _cssColor(_backgroundColor),
          'color': _cssColor(_foregroundColor),
          'font-family': '${_fontFamilies[_fontFamily]} !important',
          'line-height': '$_lineHeight !important',
          'padding-left': '${_pageMargin}px !important',
          'padding-right': '${_pageMargin}px !important',
          'padding-top': '${_verticalPageMargin}px !important',
          'padding-bottom': '${_verticalPageMargin}px !important',
        },
        'p': {
          'font-family': _fontFamilies[_fontFamily]!,
          'line-height': _lineHeight.toString(),
          'margin-bottom': '${_paragraphSpacing}em !important',
          'text-align':
              '${_alignment == 'justify' ? 'justify' : 'left'} !important',
        },
        'li, blockquote': {
          'font-family': _fontFamilies[_fontFamily]!,
          'line-height': _lineHeight.toString(),
        },
      });
    }
    return EpubTheme.custom(
      backgroundDecoration: BoxDecoration(color: _backgroundColor),
      foregroundColor: _foregroundColor,
      customCss: css,
    );
  }

  void _applyDisplaySettings() {
    if (!_settingsLoaded || widget.readerViewOverride != null) return;
    try {
      _controller.setFontSize(fontSize: _fontSize.toDouble());
      _controller.setFlow(
        flow: _preferences.flow == EpubReaderFlow.scrolled
            ? EpubFlow.scrolled
            : EpubFlow.paginated,
      );
      _controller.updateTheme(theme: _buildTheme());
    } catch (_) {
      // The updated displaySettings are also passed when EpubViewer rebuilds.
      // Ignore bridge calls made before the underlying WebView is ready.
    }
  }

  Future<void> _resetSettings() async {
    await _updatePreferences(
      const EpubReaderPreferences().copyWith(
        customThemes: _preferences.customThemes,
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

            Widget sliderControl({
              required String label,
              required String value,
              required double current,
              required double min,
              required double max,
              required int divisions,
              required ValueChanged<double> onChanged,
            }) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text(label), Text(value)],
                ),
                Slider(
                  value: current.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  divisions: divisions,
                  onChanged: onChanged,
                ),
              ],
            );

            Widget fontTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Família tipográfica'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _fontFamilies.keys
                      .map(
                        (name) => ChoiceChip(
                          label: Text(
                            'Aa  $name',
                            style: TextStyle(fontFamily: _fontFamilies[name]),
                          ),
                          selected: _fontFamily == name,
                          onSelected: (_) => update(
                            () => _updatePreferences(
                              _preferences.copyWith(
                                fontFamily: name,
                                preset: EpubReaderPreset.custom,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                sliderControl(
                  label: 'Tamanho da fonte',
                  value: '$_fontSize px',
                  current: _fontSize.toDouble(),
                  min: 14,
                  max: 40,
                  divisions: 26,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        fontSize: v.round(),
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                sliderControl(
                  label: 'Espaçamento entre linhas',
                  value: _lineHeight.toStringAsFixed(1),
                  current: _lineHeight,
                  min: 1,
                  max: 2.5,
                  divisions: 15,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        lineHeight: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                sliderControl(
                  label: 'Espaçamento entre parágrafos',
                  value: '${_paragraphSpacing.toStringAsFixed(1)} em',
                  current: _paragraphSpacing,
                  min: 0,
                  max: 3,
                  divisions: 30,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        paragraphSpacing: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Prévia: ajuste a tipografia para encontrar uma leitura confortável.',
                    style: TextStyle(
                      color: _foregroundColor,
                      fontFamily: _fontFamilies[_fontFamily],
                      fontSize: _fontSize.toDouble(),
                      height: _lineHeight,
                    ),
                  ),
                ),
              ],
            );

            Widget layoutTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Cor da página'),
                Wrap(
                  spacing: 8,
                  children: [
                    _themeChoice(
                      'Branco',
                      'light',
                      const Color(0xFFFAF8F1),
                      const Color(0xFF292821),
                      (fn) => update(() async {
                        fn();
                        _applyDisplaySettings();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Creme / Sépia',
                      'sepia',
                      const Color(0xFFF1E6CE),
                      const Color(0xFF493B2B),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Verde-claro',
                      'green',
                      const Color(0xFFEAF0E2),
                      const Color(0xFF293629),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'Preto',
                      'dark',
                      const Color(0xFF171717),
                      const Color(0xFFE8E5DE),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                    _themeChoice(
                      'AMOLED',
                      'amoled',
                      const Color(0xFF000000),
                      const Color(0xFFF4F4F4),
                      (fn) => update(() async {
                        fn();
                        await _persistSettings();
                        setState(() {});
                      }),
                      setSheetState,
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Acompanhar tema do sistema'),
                  value: _preferences.useSystemTheme,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(useSystemTheme: v),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Respeitar a formatação original do EPUB'),
                  subtitle: const Text(
                    'Mantém as fontes, margens e alinhamento definidos pelo editor do livro.',
                  ),
                  value: _preferences.respectPublisherStyles,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(respectPublisherStyles: v),
                    ),
                  ),
                ),
                const Divider(),
                const Text('Modo de leitura'),
                SegmentedButton<EpubReaderFlow>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderFlow.paginated,
                      icon: Icon(Icons.menu_book),
                      label: Text('Páginas'),
                    ),
                    ButtonSegment(
                      value: EpubReaderFlow.scrolled,
                      icon: Icon(Icons.swap_vert),
                      label: Text('Rolagem'),
                    ),
                  ],
                  selected: {_preferences.flow},
                  onSelectionChanged: (v) => update(() => _setFlow(v.first)),
                ),
                if (_preferences.flow == EpubReaderFlow.scrolled)
                  const Text(
                    'A navegação por capítulos pode apresentar limitações nesta engine durante a rolagem contínua.',
                  ),
                const SizedBox(height: 12),
                const Text('Margens'),
                SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: 4, label: Text('Pequenas')),
                    ButtonSegment(value: 12, label: Text('Médias')),
                    ButtonSegment(value: 24, label: Text('Grandes')),
                  ],
                  selected: {
                    _pageMargin < 8
                        ? 4.0
                        : _pageMargin < 18
                        ? 12.0
                        : 24.0,
                  },
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        pageMargin: v.first,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                sliderControl(
                  label: 'Margens verticais',
                  value: '${_verticalPageMargin.round()} px',
                  current: _verticalPageMargin,
                  min: 0,
                  max: 32,
                  divisions: 16,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        verticalPageMargin: v,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Alinhamento'),
                SegmentedButton<EpubReaderAlignment>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderAlignment.left,
                      icon: Icon(Icons.format_align_left),
                      label: Text('Esquerda'),
                    ),
                    ButtonSegment(
                      value: EpubReaderAlignment.justify,
                      icon: Icon(Icons.format_align_justify),
                      label: Text('Justificado'),
                    ),
                  ],
                  selected: {_preferences.alignment},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(
                        alignment: v.first,
                        preset: EpubReaderPreset.custom,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Orientação da tela'),
                SegmentedButton<EpubReaderOrientationLock>(
                  segments: const [
                    ButtonSegment(
                      value: EpubReaderOrientationLock.system,
                      label: Text('Sistema'),
                    ),
                    ButtonSegment(
                      value: EpubReaderOrientationLock.current,
                      label: Text('Travar atual'),
                    ),
                  ],
                  selected: {_preferences.orientationLock},
                  onSelectionChanged: kIsWeb
                      ? null
                      : (v) => update(() => _setOrientationLock(v.first)),
                ),
                if (kIsWeb)
                  const Text(
                    'O bloqueio de orientação depende do suporte do navegador e não está disponível nesta versão Web.',
                  ),
              ],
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
                        _preferences.preset == item.$1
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
                    final theme = EpubReaderCustomTheme(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: name.trim(),
                      preferences: _preferences.copyWith(
                        customThemes: const [],
                      ),
                    );
                    await update(
                      () => _updatePreferences(
                        _preferences.copyWith(
                          customThemes: [..._preferences.customThemes, theme],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Salvar configuração como tema'),
                ),
                if (_preferences.customThemes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Meus temas'),
                  for (final theme in _preferences.customThemes)
                    Card(
                      child: ListTile(
                        title: Text(theme.name),
                        subtitle: Text(
                          '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
                        ),
                        onTap: () => update(
                          () => _updatePreferences(
                            theme.preferences.copyWith(
                              customThemes: _preferences.customThemes,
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
                              final items = _preferences.customThemes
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
                                  _preferences.copyWith(customThemes: items),
                                ),
                              );
                            } else if (action == 'delete') {
                              await update(
                                () => _updatePreferences(
                                  _preferences.copyWith(
                                    customThemes: _preferences.customThemes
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
              ],
            );

            Widget moreTab() => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Régua de leitura'),
                  subtitle: const Text(
                    'Sobreposição visual disponível apenas no Android nesta versão.',
                  ),
                  value: _preferences.rulerEnabled && !kIsWeb,
                  onChanged: kIsWeb
                      ? null
                      : (v) => update(
                          () => _updatePreferences(
                            _preferences.copyWith(rulerEnabled: v),
                          ),
                        ),
                ),
                if (!kIsWeb && _preferences.rulerEnabled)
                  sliderControl(
                    label: 'Altura da régua',
                    value: '${_preferences.rulerHeight.round()} px',
                    current: _preferences.rulerHeight,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    onChanged: (v) => update(
                      () => _updatePreferences(
                        _preferences.copyWith(rulerHeight: v),
                      ),
                    ),
                  ),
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
                  selected: {_preferences.progressDisplay},
                  onSelectionChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(progressDisplay: v.first),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar relógio'),
                  value: _preferences.showClock,
                  onChanged: (v) => update(
                    () =>
                        _updatePreferences(_preferences.copyWith(showClock: v)),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ações ao selecionar texto'),
                  value: _preferences.annotationSelectionMenu,
                  onChanged: (v) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(annotationSelectionMenu: v),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Leitura em voz alta'),
                  subtitle: const Text(
                    'Lê o texto extraído da página atual e acompanha a palavra falada no indicador. Avance para a próxima página e inicie novamente.',
                  ),
                  trailing: IconButton.filledTonal(
                    tooltip: _ttsSpeaking
                        ? 'Parar leitura'
                        : 'Ler página atual',
                    onPressed: _failed ? null : _startOrStopTts,
                    icon: Icon(_ttsSpeaking ? Icons.stop : Icons.play_arrow),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Velocidade da leitura em voz alta'),
                  subtitle: Text(
                    '${(_preferences.speechRate * 100).round()}% da escala do motor de voz',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Voz utilizada'),
                  subtitle: Text(
                    _preferences.ttsVoiceName == null
                        ? 'Voz padrão do aparelho'
                        : '${_preferences.ttsVoiceName} · ${_preferences.ttsVoiceLocale ?? ''}',
                  ),
                  trailing: const Icon(Icons.record_voice_over_outlined),
                  onTap: _chooseTtsVoice,
                ),
                Slider(
                  value: _preferences.speechRate.clamp(0.25, 1.0),
                  min: 0.25,
                  max: 1.0,
                  divisions: 15,
                  label: '${(_preferences.speechRate * 100).round()}%',
                  onChanged: (value) => update(
                    () => _updatePreferences(
                      _preferences.copyWith(speechRate: value),
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Botões de volume viram páginas'),
                  subtitle: Text(
                    _preferences.flow == EpubReaderFlow.paginated
                        ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                        : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
                  ),
                  value: _preferences.volumePageTurning,
                  onChanged: _preferences.flow != EpubReaderFlow.paginated
                      ? null
                      : (enabled) => update(
                          () => _updatePreferences(
                            _preferences.copyWith(volumePageTurning: enabled),
                          ),
                        ),
                ),
                if (!kIsWeb) ...[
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
                if (!kIsWeb)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.auto_awesome_motion_outlined),
                    title: const Text('Animação de encaixe Android'),
                    subtitle: const Text(
                      'Usa a animação nativa de snap da engine. Experimental: a engine documenta possível falha no callback de progresso enquanto a animação está ativa.',
                    ),
                    value: _preferences.pageAnimation,
                    onChanged: (enabled) => update(
                      () => _updatePreferences(
                        _preferences.copyWith(pageAnimation: enabled),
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

  Future<String?> _askThemeName({String initialValue = ''}) async {
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(initialValue.isEmpty ? 'Novo tema' : 'Renomear tema'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 32,
          decoration: const InputDecoration(labelText: 'Nome do tema'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Widget _themeChoice(
    String label,
    String value,
    Color background,
    Color foreground,
    Future<void> Function(VoidCallback) change,
    StateSetter setSheetState,
  ) {
    final selected = _readingTheme == value;
    return ChoiceChip(
      selected: selected,
      avatar: CircleAvatar(
        backgroundColor: background,
        child: Icon(Icons.text_fields, size: 14, color: foreground),
      ),
      label: Text(label),
      onSelected: (_) async {
        await change(() => _readingTheme = value);
        setSheetState(() {});
      },
    );
  }

  Future<void> _addBookmark() async {
    try {
      final location = await _controller.getCurrentLocation();
      final id = widget.book['id'] as String;
      final current = widget.box.get(id);
      if (current is! Map) return;
      final bookmarks = (current['bookmarks'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (bookmarks.any((item) => item['cfi'] == location.startCfi)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Esta posição já está marcada.')),
          );
        }
        return;
      }
      bookmarks.add({
        'cfi': location.startCfi,
        'progress': location.progress,
        'createdAt': DateTime.now().toIso8601String(),
      });
      await widget.box.put(id, {
        ...Map<String, dynamic>.from(current),
        'bookmarks': bookmarks,
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Marcador salvo.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar o marcador.')),
        );
      }
    }
  }

  Future<void> _showBookmarks() async {
    final current = widget.box.get(widget.book['id']);
    final bookmarks = current is Map
        ? (current['bookmarks'] as List? ?? const [])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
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
                              _controller.display(cfi: item['cfi'] as String);
                            },
                            trailing: IconButton(
                              tooltip: 'Excluir marcador',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final id = widget.book['id'] as String;
                                final value = widget.box.get(id);
                                if (value is! Map) return;
                                final next =
                                    (value['bookmarks'] as List? ?? const [])
                                        .whereType<Map>()
                                        .where(
                                          (entry) =>
                                              entry['cfi'] != item['cfi'],
                                        )
                                        .toList();
                                await widget.box.put(id, {
                                  ...Map<String, dynamic>.from(value),
                                  'bookmarks': next,
                                });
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

    final bookId = widget.book['id'] as String;
    final cfi = annotation['cfi'];
    final current = widget.box.get(bookId);
    if (current is Map) {
      final updated = (current['annotations'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .map((item) {
            if (item['cfi'] == cfi) {
              item['note'] = controller.text.trim();
            }
            return item;
          })
          .toList();
      await widget.box.put(bookId, {
        ...Map<String, dynamic>.from(current),
        'annotations': updated,
      });
      annotation['note'] = controller.text.trim();
    }
    controller.dispose();
    return true;
  }

  Future<void> _showAnnotations() async {
    final bookId = widget.book['id'] as String;
    final current = widget.box.get(bookId);
    final annotations = current is Map
        ? (current['annotations'] as List? ?? const [])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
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
                                        _controller.display(cfi: cfi);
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
                                          if (isUnderline) {
                                            _controller.removeUnderline(
                                              cfi: cfi,
                                            );
                                          } else {
                                            _controller.removeHighlight(
                                              cfi: cfi,
                                            );
                                          }
                                        }
                                        final latest = widget.box.get(bookId);
                                        if (latest is Map) {
                                          final remaining =
                                              (latest['annotations'] as List? ??
                                                      const [])
                                                  .whereType<Map>()
                                                  .where(
                                                    (entry) =>
                                                        entry['cfi'] != cfi,
                                                  )
                                                  .toList();
                                          await widget.box.put(bookId, {
                                            ...Map<String, dynamic>.from(
                                              latest,
                                            ),
                                            'annotations': remaining,
                                          });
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
              _controller.display(cfi: chapter.href);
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
                                final found = await _controller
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
                      final found = await _controller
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
                          _controller.display(cfi: results[index].cfi);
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
      if (underline) {
        _controller.addUnderline(cfi: cfi);
      } else {
        _controller.addHighlight(cfi: cfi, color: Color(color));
      }
      final id = widget.book['id'] as String;
      final current = widget.box.get(id);
      if (current is Map) {
        final annotations = (current['annotations'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        annotations.removeWhere((item) => item['cfi'] == cfi);
        annotations.add({
          'cfi': cfi,
          'text': selection.selectedText,
          'note': '',
          'type': underline ? 'underline' : 'highlight',
          'color': color,
          'createdAt': DateTime.now().toIso8601String(),
        });
        await widget.box.put(id, {
          ...Map<String, dynamic>.from(current),
          'annotations': annotations,
        });
      }
      _controller.clearSelection();
      if (mounted) setState(() => _selectedText = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a anotação.')),
        );
      }
    }
  }

  Future<void> _restoreAnnotations() async {
    final current = widget.box.get(widget.book['id']);
    if (current is! Map) return;
    final annotations = (current['annotations'] as List? ?? const [])
        .whereType<Map>();
    for (final annotation in annotations) {
      final cfi = annotation['cfi'];
      if (cfi is! String || cfi.isEmpty) continue;
      if (annotation['type'] == 'underline') {
        _controller.addUnderline(cfi: cfi);
      } else {
        final color = (annotation['color'] as num?)?.toInt() ?? 0xFFFFE082;
        _controller.addHighlight(cfi: cfi, color: Color(color));
      }
    }
  }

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

  void _onTextSelected(EpubTextSelection selection) {
    if (!mounted || !_preferences.annotationSelectionMenu) return;
    setState(() => _selectedText = selection);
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
                PopupMenuItem(
                  value: 0xFFFFE082,
                  child: Text('Amarelo'),
                ),
                PopupMenuItem(
                  value: 0xFFA5D6A7,
                  child: Text('Verde'),
                ),
                PopupMenuItem(
                  value: 0xFF90CAF9,
                  child: Text('Azul'),
                ),
                PopupMenuItem(
                  value: 0xFFF48FB1,
                  child: Text('Rosa'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text('Destacar'),
              ),
            ),
            TextButton(
              onPressed: _copySelectedText,
              child: const Text('Copiar'),
            ),
            TextButton(
              onPressed: _shareSelectedText,
              child: const Text('Compartilhar'),
            ),
            TextButton(
              onPressed: () => _saveAnnotation(underline: true),
              child: const Text('Sublinhar'),
            ),
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }

  void _onRelocated(EpubLocation location) {
    if (_ttsSpeaking) {
      _ttsStopRequested = true;
      unawaited(_stopTtsSafely());
      _ttsSpeaking = false;
      _spokenWord = null;
    }
    final previousProgress = _currentLocation?.progress;
    if (previousProgress != null && location.progress < previousProgress) {
      _readingSessionStartedAt = DateTime.now();
      _readingSessionStartProgress = location.progress;
    } else {
      _readingSessionStartedAt ??= DateTime.now();
      _readingSessionStartProgress ??= location.progress;
    }
    if (mounted) setState(() => _currentLocation = location);
    unawaited(_savePosition(location));
  }

  String? get _estimatedRemainingLabel {
    final current = _currentLocation?.progress;
    final startedAt = _readingSessionStartedAt;
    final startProgress = _readingSessionStartProgress;
    if (current == null || startedAt == null || startProgress == null) {
      return null;
    }
    final advanced = current - startProgress;
    final elapsed = DateTime.now().difference(startedAt);
    if (advanced < 0.002 || elapsed.inSeconds < 30 || current >= 1) {
      return null;
    }
    final remainingSeconds = (elapsed.inSeconds * (1 - current) / advanced)
        .round();
    if (remainingSeconds <= 0 || remainingSeconds > 60 * 60 * 24 * 30) {
      return null;
    }
    final duration = Duration(seconds: remainingSeconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '~${hours}h ${minutes}min restantes';
    return '~${duration.inMinutes} min restantes';
  }

  Future<void> _savePosition(EpubLocation location) async {
    final id = widget.book['id'] as String;
    final current = widget.box.get(id);
    if (current is! Map) return;
    await widget.box.put(id, <String, dynamic>{
      ...Map<String, dynamic>.from(current),
      'cfi': location.startCfi,
      'progress': location.progress,
    });
  }

  @override
  void initState() {
    super.initState();
    _readerPlatformChannel.setMethodCallHandler(_handleReaderPlatformCall);
    _tts.setStartHandler(() {
      if (mounted) {
        setState(() => _ttsSpeaking = true);
      }
    });
    _tts.setProgressHandler((text, startOffset, endOffset, word) {
      if (mounted) {
        setState(() => _spokenWord = word);
      }
    });
    _tts.setCompletionHandler(() {
      if (mounted && !_ttsStopRequested) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    });
    _tts.setErrorHandler((message) {
      if (mounted) {
        setState(() {
          _ttsSpeaking = false;
          _spokenWord = null;
        });
      }
    });
    unawaited(_loadSettings());
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _preferences.showClock) {
        setState(() => _clockNow = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    unawaited(_stopTtsSafely());
    _readerPlatformChannel.setMethodCallHandler(null);
    if (!kIsWeb) {
      unawaited(
        _readerPlatformChannel.invokeMethod<void>(
          'setVolumePageTurningEnabled',
          {'enabled': false},
        ),
      );
      if (_brightnessChanged) {
        unawaited(
          _readerPlatformChannel.invokeMethod<void>(
            'resetApplicationBrightness',
          ),
        );
      }
    }
    if (!kIsWeb &&
        _preferences.orientationLock == EpubReaderOrientationLock.current) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    super.dispose();
  }

  String get _clockLabel =>
      '${_clockNow.hour.toString().padLeft(2, '0')}:${_clockNow.minute.toString().padLeft(2, '0')}';

  Widget _readerFooter() {
    final progress = (_currentLocation?.progress ?? _progress(widget.book))
        .clamp(0.0, 1.0);
    return Material(
      color: _backgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_ttsSpeaking && _spokenWord != null)
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Lendo: $_spokenWord',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (_preferences.progressDisplay !=
                  EpubReaderProgressDisplay.hidden)
                LinearProgressIndicator(
                  value: _locationReady ? progress : null,
                  minHeight: 2,
                  color: _foregroundColor,
                  backgroundColor: _foregroundColor.withValues(alpha: 0.12),
                ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: _failed ? null : _controller.prev,
                    icon: Icon(Icons.chevron_left, color: _foregroundColor),
                  ),
                  Expanded(
                    child: Text(
                      switch (_preferences.progressDisplay) {
                        EpubReaderProgressDisplay.hidden => '',
                        EpubReaderProgressDisplay.timeRemaining =>
                          _estimatedRemainingLabel ?? 'Calculando ritmo…',
                        EpubReaderProgressDisplay.location =>
                          _locationReady
                              ? '${(progress * 100).round()}% lido'
                              : 'Calculando progresso…',
                      },
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _foregroundColor, fontSize: 12),
                    ),
                  ),
                  if (_currentLocation?.chapterPage != null &&
                      _currentLocation?.chapterTotalPages != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${_currentLocation!.chapterPage}/${_currentLocation!.chapterTotalPages}',
                        semanticsLabel:
                            'Página ${_currentLocation!.chapterPage} de ${_currentLocation!.chapterTotalPages} do capítulo',
                        style: TextStyle(color: _foregroundColor, fontSize: 11),
                      ),
                    ),
                  if (_preferences.showClock)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        _clockLabel,
                        style: TextStyle(color: _foregroundColor, fontSize: 12),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Próxima página',
                    onPressed: _failed ? null : _controller.next,
                    icon: Icon(Icons.chevron_right, color: _foregroundColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bookBytes(widget.book['bytes'] as List);
    final cfi = widget.book['cfi'] as String?;

    final reader =
        widget.readerViewOverride ??
        EpubViewer(
          epubController: _controller,
          epubSource: EpubSource.fromData(bytes),
          initialCfi: cfi,
          displaySettings: EpubDisplaySettings(
            flow: _preferences.flow == EpubReaderFlow.scrolled
                ? EpubFlow.scrolled
                : EpubFlow.paginated,
            snap: true,
            fontSize: _fontSize,
            theme: _buildTheme(),
            allowScriptedContent: false,
            useSnapAnimationAndroid: _preferences.pageAnimation && !kIsWeb,
          ),
          onEpubLoaded: () => unawaited(_restoreAnnotations()),
          onLocationLoaded: () {
            if (mounted) setState(() => _locationReady = true);
          },
          onChaptersLoaded: (chapters) {
            if (mounted) setState(() => _chapters = chapters);
          },
          onTextSelected: _onTextSelected,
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

    return Scaffold(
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
                  ],
                ),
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
            if (_preferences.rulerEnabled && !kIsWeb)
              Center(
                child: IgnorePointer(
                  child: Container(
                    height: _preferences.rulerHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0x48FFE082),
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
  }
}
