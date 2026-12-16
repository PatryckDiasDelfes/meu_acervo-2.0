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
    required this.save,
    this.engine = const PlatformTransport(),
  });
  final Uint8List bytes;
  final String? position;
  final Future<void> Function(String) save;
  final FoliateTransport engine;
  @override
  State<FoliatePage> createState() => _State();
}

class _State extends State<FoliatePage> {
  Widget? host;
  bool failed = false;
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
      final js = await rootBundle.loadString('assets/foliate/reader.js');
      final shell = await rootBundle.loadString('assets/foliate/shell.html');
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
          .replaceFirst('SOURCE', js);
      setState(
        () => host = widget.engine.render(
          html,
          widget.bytes,
          widget.position,
          event,
        ),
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
      if (data['ready'] == true) timeout?.cancel();
      final cfi = data['cfi'];
      if (cfi is String && cfi.startsWith('epubcfi(') && cfi.endsWith(')')) {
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
      await widget.save(cfi);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    timeout?.cancel();
    unawaited(flush());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(saveFailed ? 'Posição não salva' : 'Foliate · leitura local'),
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
