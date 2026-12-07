import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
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
  late final EpubController _controller = EpubController();
  bool _failed = false;
  bool _controlsVisible = true;
  bool _settingsLoaded = false;
  bool _locationReady = false;
  EpubReaderPreferences _preferences = const EpubReaderPreferences();
  EpubLocation? _currentLocation;
  List<EpubChapter> _chapters = const [];
  EpubTextSelection? _selectedText;
  bool _searchBusy = false;
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  int _fontSize = 18;
  double _lineHeight = 1.6;
  double _paragraphSpacing = 0.8;
  double _pageMargin = 8;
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
  };

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw != null) {
      try {
        final values = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _preferences = EpubReaderPreferences.fromJson(values);
        _fontSize = _preferences.fontSize.clamp(14, 32).toInt();
        _lineHeight = _preferences.lineHeight.clamp(1.2, 2.2).toDouble();
        _paragraphSpacing = _preferences.paragraphSpacing.clamp(0, 2).toDouble();
        _pageMargin = _preferences.pageMargin.clamp(0, 24).toDouble();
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
    if (mounted) setState(() {});
    _applyDisplaySettings();
  }


  Future<void> _persistSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _preferences = _preferences.copyWith(
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      paragraphSpacing: _paragraphSpacing,
      pageMargin: _pageMargin,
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
      _fontSize = next.fontSize.clamp(14, 40).toInt();
      _lineHeight = next.lineHeight;
      _paragraphSpacing = next.paragraphSpacing;
      _pageMargin = next.pageMargin;
      _fontFamily = _fontFamilies.containsKey(next.fontFamily) ? next.fontFamily : 'Georgia';
      _readingTheme = next.theme.name;
      _alignment = next.alignment.name;
    });
    _applyDisplaySettings();
    await _persistSettings();
  }

  Future<void> _applyPreset(EpubReaderPreset preset) =>
      _updatePreferences(_preferences.applyPreset(preset));

  Future<void> _setFlow(EpubReaderFlow flow) async {
    await _updatePreferences(_preferences.copyWith(flow: flow));
  }

  Future<void> _setOrientationLock(EpubReaderOrientationLock lock) async {
    await _updatePreferences(_preferences.copyWith(orientationLock: lock));
    if (kIsWeb) return;
    if (lock == EpubReaderOrientationLock.system) {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      return;
    }
    final orientation = MediaQuery.orientationOf(context);
    await SystemChrome.setPreferredOrientations(
      orientation == Orientation.portrait
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
  }

  Future<void> _resetSettings() async {
    await _updatePreferences(const EpubReaderPreferences());
    if (!kIsWeb) {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
  }

  Color get _backgroundColor => switch (_readingTheme) {
    'dark' => const Color(0xFF171717),
    'sepia' => const Color(0xFFF1E6CE),
    'green' => const Color(0xFFEAF0E2),
    _ => const Color(0xFFFAF8F1),
  };

  Color get _foregroundColor => switch (_readingTheme) {
    'dark' => const Color(0xFFE8E5DE),
    'sepia' => const Color(0xFF493B2B),
    'green' => const Color(0xFF293629),
    _ => const Color(0xFF292821),
  };

  String _cssColor(Color color) =>
      '#${(color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';

  EpubTheme _buildTheme() => EpubTheme.custom(
    backgroundDecoration: BoxDecoration(color: _backgroundColor),
    foregroundColor: _foregroundColor,
    customCss: {
      'html, body': {
        'background': _cssColor(_backgroundColor),
        'color': _cssColor(_foregroundColor),
        'font-family': '${_fontFamilies[_fontFamily]} !important',
        'line-height': '$_lineHeight !important',
        'padding-left': '${_pageMargin}px !important',
        'padding-right': '${_pageMargin}px !important',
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
    },
  );

  void _applyDisplaySettings() {
    if (!_settingsLoaded || widget.readerViewOverride != null) return;
    _controller.setFontSize(fontSize: _fontSize.toDouble());
    _controller.setFlow(
      flow: _preferences.flow == EpubReaderFlow.scrolled
          ? EpubFlow.scrolled
          : EpubFlow.paginated,
    );
    _controller.updateTheme(theme: _buildTheme());
  }

  Future<void> _resetSettings() async {
    setState(() {
      _fontSize = 18;
      _lineHeight = 1.6;
      _paragraphSpacing = 0.8;
      _pageMargin = 8;
      _fontFamily = 'Georgia';
      _readingTheme = 'light';
      _alignment = 'left';
    });
    _applyDisplaySettings();
    await _persistSettings();
  }

  Future<void> _showReadingSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> change(VoidCallback update) async {
            setState(update);
            setSheetState(() {});
            _applyDisplaySettings();
            await _persistSettings();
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
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleSmall),
                  Text(value),
                ],
              ),
              Slider(
                value: current.clamp(min, max),
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged,
              ),
            ],
          );

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                20 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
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
                          onPressed: () async {
                            await _resetSettings();
                            setSheetState(() {});
                          },
                          child: const Text('Restaurar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Tema', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _themeChoice(
                          'Claro',
                          'light',
                          const Color(0xFFFAF8F1),
                          const Color(0xFF292821),
                          change,
                          setSheetState,
                        ),
                        _themeChoice(
                          'Sépia',
                          'sepia',
                          const Color(0xFFF1E6CE),
                          const Color(0xFF493B2B),
                          change,
                          setSheetState,
                        ),
                        _themeChoice(
                          'Escuro',
                          'dark',
                          const Color(0xFF171717),
                          const Color(0xFFE8E5DE),
                          change,
                          setSheetState,
                        ),
                        _themeChoice(
                          'Verde suave',
                          'green',
                          const Color(0xFFEAF0E2),
                          const Color(0xFF293629),
                          change,
                          setSheetState,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Fonte',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _fontFamily,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      items: _fontFamilies.keys
                          .map(
                            (name) => DropdownMenuItem(
                              value: name,
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontFamily: _fontFamilies[name],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) change(() => _fontFamily = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    sliderControl(
                      label: 'Tamanho da fonte',
                      value: '$_fontSize px',
                      current: _fontSize.toDouble(),
                      min: 14,
                      max: 32,
                      divisions: 18,
                      onChanged: (v) => change(() => _fontSize = v.round()),
                    ),
                    sliderControl(
                      label: 'Espaçamento entre linhas',
                      value: _lineHeight.toStringAsFixed(1),
                      current: _lineHeight,
                      min: 1.2,
                      max: 2.2,
                      divisions: 10,
                      onChanged: (v) => change(() => _lineHeight = v),
                    ),
                    sliderControl(
                      label: 'Espaçamento entre parágrafos',
                      value: '${_paragraphSpacing.toStringAsFixed(1)} em',
                      current: _paragraphSpacing,
                      min: 0,
                      max: 2,
                      divisions: 20,
                      onChanged: (v) => change(() => _paragraphSpacing = v),
                    ),
                    sliderControl(
                      label: 'Margens laterais',
                      value: '${_pageMargin.round()} px',
                      current: _pageMargin,
                      min: 0,
                      max: 24,
                      divisions: 12,
                      onChanged: (v) => change(() => _pageMargin = v),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Alinhamento',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'left',
                          icon: Icon(Icons.format_align_left),
                          label: Text('Esquerda'),
                        ),
                        ButtonSegment(
                          value: 'justify',
                          icon: Icon(Icons.format_align_justify),
                          label: Text('Justificado'),
                        ),
                      ],
                      selected: {_alignment},
                      onSelectionChanged: (v) =>
                          change(() => _alignment = v.first),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _backgroundColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      child: Text(
                        'A leitura deve ser confortável. Ajuste fonte, linhas e margens até encontrar seu ritmo.',
                        style: TextStyle(
                          color: _foregroundColor,
                          fontFamily: _fontFamilies[_fontFamily],
                          fontSize: _fontSize.toDouble(),
                          height: _lineHeight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Concluir'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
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
    unawaited(_loadSettings());
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bookBytes(widget.book['bytes'] as List);
    final cfi = widget.book['cfi'] as String?;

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
                IconButton(
                  tooltip: 'Página anterior',
                  onPressed: _failed ? null : _controller.prev,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Próxima página',
                  onPressed: _failed ? null : _controller.next,
                  icon: const Icon(Icons.chevron_right),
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
        child:
            widget.readerViewOverride ??
            EpubViewer(
              epubController: _controller,
              epubSource: EpubSource.fromData(bytes),
              initialCfi: cfi,
              displaySettings: EpubDisplaySettings(
                flow: EpubFlow.paginated,
                snap: true,
                fontSize: _fontSize,
                theme: _buildTheme(),
                allowScriptedContent: false,
              ),
              onRelocated: _savePosition,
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
            ),
      ),
    );
  }
}
