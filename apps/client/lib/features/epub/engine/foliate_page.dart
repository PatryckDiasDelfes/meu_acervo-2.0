import 'foliate_event.dart';
import '../presentation/services/epub_reader_annotation_export_service.dart';
import '../presentation/services/epub_reader_text_selection_service.dart';
import '../data/range_source.dart';
import '../../reading/data/epub_meter.dart';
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
  late final dwell = ReadingDwell(record);

  late final history = EpubMeter.open(widget.account);
  Timer? _upload;
  Future<void> syncMeter() async {
    _upload?.cancel();
    _upload = null;
    final remote = widget.store.sync;
    if (remote == null) return;

    try {
      final meter = await history;
      await meter.reconcile(widget.store.hash, (after, events) async {
        if (remote.client.auth.currentUser?.id != remote.accountId) return [];
        return await remote.client
            .rpc<List>(
              'sync_epub_meter',
              params: {
                'p_owner': remote.accountId,
                'p_book': remote.hash,
                'p_after': after,
                'p_events': events,
              },
            )
            .timeout(const Duration(seconds: 6));
      });
    } catch (_) {
      // Offline or migration pending. Pending spans remain in the local journal.
    }
  }

  Future<void> record(ReadingSpan span) async {
    try {
      final meter = await history;
      await meter.record(
        widget.store.hash,
        span,
        DateTime.now(),
        enqueue: widget.store.sync != null,
      );
      if (mounted && widget.store.sync != null) {
        _upload ??= Timer(const Duration(minutes: 1), () {
          _upload = null;
          unawaited(syncMeter());
        });
      }
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    dwell.active(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) {
      unawaited(position.flush());
      if (_upload != null) unawaited(syncMeter());
    }
  }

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
    if (mounted) setState(() => saveFailed = true);
  });
  Future<void> change(Map data) async {
    try {
      await widget.store.change(data);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  Timer? timeout;
  bool saveFailed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
    dwell.active(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );

    unawaited(syncMeter());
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
      final resume = widget.store.resume(widget.position);
      final (shell, position) = await (template(), resume).wait;
      if (!mounted) return;
      final accent = Theme.of(context).colorScheme.primary
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2);
      final html = shell
          .replaceFirst('ACCENT', '#$accent')
          .replaceFirst(
            'id="state"></script>',
            'id="state">${jsonEncode(widget.store.readerState).replaceAll("<", r"\u003c")}</script>',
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
    dwell.show(null);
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
      final meter = await history;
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
      if (mounted) setState(() => saveFailed = true);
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
      case PositionEvent(:final location):
        if (ready) {
          unawaited(
            widget.store.checkpoint(location).catchError((Object _) {
              if (mounted && !saveFailed) setState(() => saveFailed = true);
            }),
          );
          position.schedule(location);
        }
      case VisibilityEvent(:final span):
        dwell.show(span);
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
    if (_upload != null) unawaited(syncMeter());
    voice.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    dwell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: failed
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
              ],
            ),
    ),
  );
}
