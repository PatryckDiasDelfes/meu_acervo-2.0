import '../widgets/dialogs/resume_position_dialog.dart';
import 'foliate_event.dart';
import '../services/platform/epub_reader_platform_adapter.dart';
import '../services/export/epub_reader_annotation_export_service.dart';
import '../services/platform/epub_reader_text_selection_service.dart';
import '../data/range_source.dart';
import 'foliate_meter_session.dart';
import 'foliate_store.dart';

import 'foliate_position.dart';
import 'foliate_voice.dart';

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'host_native.dart' if (dart.library.js_interop) 'host_web.dart';

abstract interface class FoliateTransport {
  Widget render(
    String html,
    Uint8List bytes,
    String? location,
    ValueChanged<String> event,
  );
}

class PlatformTransport implements FoliateTransport {
  const PlatformTransport([this.source]);
  final RangeSource? source;
  @override
  Widget render(
    String html,
    Uint8List bytes,
    String? location,
    ValueChanged<String> event,
  ) => FoliateHost(html, bytes, location, event, source: source);
}

class FoliatePage extends StatefulWidget {
  const FoliatePage({
    super.key,
    required this.bytes,
    required this.position,
    required this.store,
    required this.account,
    this.engine = const PlatformTransport(),
  });
  final Uint8List bytes;
  final String? position;
  final FoliateStore store;
  final String account;
  final FoliateTransport engine;
  @override
  State<FoliatePage> createState() => _State();
}

class _State extends State<FoliatePage> with WidgetsBindingObserver {
  late final meterSession = FoliateMeterSession(
    widget.account,
    widget.store.hash,
    widget.store.sync,
    _saveError,
    onSyncFailure: _syncError,
    onSyncSuccess: _syncRecovered,
  );
  void _saveError() {
    if (mounted && !saveFailed) setState(() => saveFailed = true);
  }

  void _syncError() {
    if (mounted && !syncPending) setState(() => syncPending = true);
  }

  void _syncRecovered() {
    if (mounted && syncPending) setState(() => syncPending = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!kIsWeb && state == AppLifecycleState.resumed) {
      unawaited(platform.immersive(true));
    }
    meterSession.active(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) {
      unawaited(position.flush());
    }
  }

  final platform = EpubReaderPlatformAdapter();
  Widget? host;
  bool failed = false;
  bool ready = false;
  late final voice = FoliateVoice(() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voz indisponível neste dispositivo.')),
      );
    }
  });
  late final position = FoliatePosition(widget.store.save, () {
    _saveError();
  });
  Future<void> change(Map data) async {
    try {
      await widget.store.change(data);
    } catch (_) {
      _saveError();
    }
  }

  Timer? timeout;
  bool saveFailed = false;
  bool syncPending = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      unawaited(platform.immersive(true));
    }
    meterSession.active(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );

    unawaited(meterSession.sync());
    timeout = Timer(const Duration(seconds: 45), fail);
    unawaited(load());
  }

  // Share only immutable assets. Never cache account state or EPUB bytes.
  static String? _template;
  static Future<String> template() async {
    if (_template case final String cached) return cached;
    final (js, shell) = await (
      rootBundle.loadString('assets/foliate/reader.js'),
      rootBundle.loadString('assets/foliate/shell.html'),
    ).wait;
    return _template = shell
        .replaceFirst(
          'HASH',
          base64Encode(sha256.convert(utf8.encode(js)).bytes),
        )
        .replaceFirst('SOURCE', js);
  }

  Future<void> load() async {
    try {
      final resume = widget.store.resume(
        widget.position,
        acceptRemote: (location) async {
          if (!mounted) return false;
          timeout?.cancel();
          final confirmed = await confirmRemoteEpubPosition(context, location);
          if (mounted) timeout = Timer(const Duration(seconds: 45), fail);
          return confirmed;
        },
      );
      final (shell, position, brightness) = await (
        template(),
        resume,
        platform.currentBrightness(),
      ).wait;
      if (!mounted || failed) return;
      final accent = Theme.of(context).colorScheme.primary
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2);
      final html = shell
          .replaceFirst('ACCENT', '#$accent')
          .replaceFirst(
            'id="state"></script>',
            'id="state">${jsonEncode({...widget.store.readerState, 'nativeBrightness': platform.supportsReaderControls, 'brightness': brightness}).replaceAll("<", r"\u003c")}</script>',
          );
      setState(
        () => host = widget.engine.render(html, widget.bytes, position, event),
      );
    } catch (_) {
      fail();
    }
  }

  void fail() {
    if (!mounted || failed) return;
    timeout?.cancel();
    meterSession.dwell.show(null);
    host = null;
    unawaited(position.flush());
    voice.dispose();
    setState(() => failed = true);
  }

  Future<void> lookup(String text, bool translate) async {
    const service = EpubReaderTextSelectionService(
      channel: MethodChannel('app.meuacervo/epub_reader'),
    );
    final result = await service.lookup(text: text, translate: translate);
    if (!mounted || result == EpubReaderTextActionResult.opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == EpubReaderTextActionResult.invalidWord
              ? 'Selecione apenas uma palavra.'
              : 'Não foi possível abrir a consulta.',
        ),
      ),
    );
  }

  Future<void> exportNotes() async {
    final store = widget.store;
    final marks = List<Map>.from(store.settings['marks'] ?? []);
    final ok = await const EpubReaderAnnotationExportService().export(
      bookId: store.id,
      title: store.latest['title']?.toString() ?? 'Livro',
      annotations: marks.map((m) => Map<String, dynamic>.from(m)).toList(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Notas exportadas.' : 'Falha ao exportar notas.'),
        ),
      );
    }
  }

  Future<void> meterSummary() async {
    try {
      final meter = await meterSession.history;
      if (!mounted) return;
      final count = meter.total(hash: widget.store.hash);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Paginômetro · $count páginas contabilizadas neste livro',
          ),
        ),
      );
    } catch (_) {
      _saveError();
    }
  }

  void event(String raw) {
    if (!mounted || failed) return;
    switch (FoliateEvent.parse(raw)) {
      case null:
        return;
      case ActionEvent(:final action):
        switch (action) {
          case ReaderAction.ready:
            if (!ready) setState(() => ready = true);
            timeout?.cancel();
          case ReaderAction.exit:
            Navigator.of(context).pop();
          case ReaderAction.error:
            fail();
          case ReaderAction.export:
            unawaited(exportNotes());
          case ReaderAction.meter:
            unawaited(meterSummary());
          case ReaderAction.stop:
            if (voice.speech != null) unawaited(voice.speak(''));
        }
      case PositionEvent(:final location, :final chapter):
        if (ready && position.schedule(location)) {
          unawaited(
            widget.store.checkpoint(location, chapter: chapter).catchError((
              Object _,
            ) {
              _saveError();
            }),
          );
        }
      case VisibilityEvent(:final span):
        if (ready) meterSession.dwell.show(span);
      case BrightnessEvent(:final value):
        unawaited(platform.setBrightness(value));
      case SpeechEvent(:final text):
        unawaited(voice.speak(text));
      case LookupEvent(:final text, :final translate):
        unawaited(lookup(text, translate));
      case EditEvent(:final data):
        unawaited(change(data));
    }
  }

  @override
  void dispose() {
    timeout?.cancel();
    unawaited(position.flush());

    voice.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb) {
      unawaited(platform.immersive(false));
    }
    unawaited(platform.resetBrightness());
    meterSession.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: failed
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Não foi possível abrir o livro.'),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Tentar abertura alternativa'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Voltar à biblioteca'),
                ),
              ],
            ),
          )
        : Stack(
            fit: StackFit.expand,
            children: [
              ?host,
              if (!ready)
                ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (saveFailed)
                const Align(
                  alignment: Alignment.topCenter,
                  child: Material(child: Text('Falha ao salvar a leitura.')),
                ),
              if (syncPending)
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: Material(
                    child: Text(
                      'Sincronização pendente. A leitura continua salva neste dispositivo.',
                    ),
                  ),
                ),
            ],
          ),
  );
}
