import '../data/range_source.dart';
import '../../reading/data/epub_meter.dart';
import 'foliate_store.dart';

import 'package:flutter_tts/flutter_tts.dart';

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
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
  int? pages;
  late final history = EpubMeter.open(widget.account);
  Timer? _upload;
  Future<void> syncMeter() async {
    _upload?.cancel();
    _upload = null;
    final remote = widget.store.sync;
    if (remote == null) return;
    final hash = widget.store.hash;
    try {
      final meter = await history;
      await meter.reconcile(hash, (after, events) async {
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
      if (mounted) setState(() => pages = meter.total(hash: hash));
    } catch (_) {
      // Offline or migration pending. Pending spans remain in the local journal.
    }
  }

  Future<void> record([ReadingSpan? span]) async {
    try {
      final meter = await history;
      if (span != null) {
        final counted = await meter.record(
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
        if (!mounted || !counted) return;
        if (pages != null) {
          setState(() => pages = pages! + 1);
          return;
        }
      }
      if (mounted) setState(() => pages = meter.total(hash: widget.store.hash));
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    dwell.active(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) {
      unawaited(flush());
      if (_upload != null) unawaited(syncMeter());
    }
  }

  Widget? host;
  bool failed = false;
  bool ready = false;
  double progress = 0;
  FlutterTts? speech;
  int voiceGeneration = 0;
  Future<void> speak(String text) async {
    final generation = ++voiceGeneration;
    try {
      final tts = speech ??= FlutterTts();
      await tts.stop();
      if (text.isEmpty || !mounted || generation != voiceGeneration) return;
      await tts.setLanguage('pt-BR');
      if (mounted && generation == voiceGeneration) await tts.speak(text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voz indisponível neste dispositivo.')),
        );
      }
    }
  }

  Future<void> change(Map data) async {
    try {
      await widget.store.change(data);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  Timer? timer, timeout;
  String? pending;
  bool saveFailed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    dwell.active(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
    unawaited(record());
    unawaited(syncMeter());
    timeout = Timer(
      const Duration(seconds: 45),
      () => setState(() => failed = true),
    );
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
            'id="state">${jsonEncode(widget.store.settings).replaceAll("<", r"\u003c")}</script>',
          );
      setState(
        () => host = widget.engine.render(html, widget.bytes, position, event),
      );
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void event(String raw) {
    if (!mounted || failed || raw.length > 8192) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return;
      if (data['error'] == true) {
        setState(() => failed = true);
        return;
      }
      if (data['ready'] == true) {
        ready = true;
        timeout?.cancel();
      }
      if (data['speak'] is String) unawaited(speak(data['speak']));
      if (data['stop'] == true && speech != null) unawaited(speak(''));
      if (data.containsKey('mark') ||
          data.containsKey('remove') ||
          data.containsKey('prefs')) {
        unawaited(change(data));
      }
      if (data.containsKey('visible')) {
        final span = data['visible'];
        dwell.show(
          span is Map &&
                  span['section'] is int &&
                  span['start'] is int &&
                  span['end'] is int
              ? (
                  section: span['section'] as int,
                  start: span['start'] as int,
                  end: span['end'] as int,
                )
              : null,
        );
      }
      if (!ready) return;
      final cfi = data['cfi'];
      if (cfi is String &&
          cfi.length <= 4096 &&
          cfi.startsWith('epubcfi(') &&
          cfi.endsWith(')')) {
        final fraction = data['progress'];
        if (fraction is num && fraction.isFinite) {
          progress = fraction.toDouble().clamp(0, 1);
        }
        pending = cfi;
        timer?.cancel();
        timer = Timer(const Duration(milliseconds: 350), flush);
      }
    } on FormatException {
      return;
    }
  }

  Future<void> flush() async {
    final cfi = pending;
    if (cfi == null) return;
    pending = null;
    try {
      await widget.store.save(cfi, progress);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    timeout?.cancel();
    unawaited(flush());
    if (_upload != null) unawaited(syncMeter());
    if (speech != null) unawaited(speak(''));
    WidgetsBinding.instance.removeObserver(this);
    dwell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(saveFailed ? 'Falha ao salvar' : 'Foliate'),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(24),
        child: Text('Paginômetro · ${pages ?? "—"} páginas neste livro'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Leitor completo'),
        ),
      ],
    ),
    body: SafeArea(
      child: failed
          ? Center(
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Abrir no leitor completo'),
              ),
            )
          : host ?? const Center(child: CircularProgressIndicator()),
    ),
  );
}
