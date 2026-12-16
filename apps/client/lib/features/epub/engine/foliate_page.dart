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
  const PlatformTransport();
  @override
  Widget render(
    String html,
    Uint8List bytes,
    String? location,
    ValueChanged<String> event,
  ) => FoliateHost(html, bytes, location, event);
}

class FoliatePage extends StatefulWidget {
  const FoliatePage({
    super.key,
    required this.bytes,
    required this.position,
    required this.store,
    this.engine = const PlatformTransport(),
  });
  final Uint8List bytes;
  final String? position;
  final FoliateStore store;
  final FoliateTransport engine;
  @override
  State<FoliatePage> createState() => _State();
}

class _State extends State<FoliatePage> {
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
    timeout = Timer(
      const Duration(seconds: 45),
      () => setState(() => failed = true),
    );
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final resume = widget.store.resume(widget.position);
      final js = await rootBundle.loadString('assets/foliate/reader.js');
      final shell = await rootBundle.loadString('assets/foliate/shell.html');
      final position = await resume;
      if (!mounted) return;
      final accent = Theme.of(context).colorScheme.primary
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2);
      final html = shell
          .replaceFirst(
            'HASH',
            base64Encode(sha256.convert(utf8.encode(js)).bytes),
          )
          .replaceFirst('ACCENT', '#$accent')
          .replaceFirst('SOURCE', js)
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
    if (speech != null) unawaited(speak(''));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(saveFailed ? 'Falha ao salvar' : 'Foliate'),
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
