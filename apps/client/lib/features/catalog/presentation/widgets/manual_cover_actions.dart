import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/isbn.dart';
import '../../data/manual_cover_file.dart';

class ManualCoverActions extends StatefulWidget {
  const ManualCoverActions({
    super.key,
    required this.select,
    required this.maxBytes,
    this.identity,
    this.enabled = true,
  });

  final ValueChanged<Uint8List> select;
  final int maxBytes;
  final ({String isbn, String title, String author, String publisher})
  Function()?
  identity;
  final bool enabled;

  @override
  State<ManualCoverActions> createState() => _ManualCoverActionsState();
}

class _ManualCoverActionsState extends State<ManualCoverActions> {
  bool _busy = false;
  String? _message;

  Future<void> _import() async {
    _start();
    try {
      final image = await pickManualCoverFile(widget.maxBytes);
      if (mounted && widget.enabled && image != null) widget.select(image);
    } catch (_) {
      final maximum = (widget.maxBytes / (1024 * 1024))
          .toStringAsFixed(1)
          .replaceAll('.', ',');
      _message =
          'Use uma imagem JPG, PNG ou WebP de até $maximum MB e 12 megapixels.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _start() => setState(() {
    _message = null;
    _busy = true;
  });

  Future<void> _search() async {
    final identity = widget.identity!();
    final code = isbn13(identity.isbn);
    final terms = [
      ?code,
      identity.title.trim(),
      identity.author.trim(),
      identity.publisher.trim(),
    ].where((term) => term.isNotEmpty).join(' ');
    if (terms.isEmpty) {
      setState(
        () => _message = 'Informe o ISBN, o título ou o autor para pesquisar.',
      );
      return;
    }
    _start();
    try {
      final opened = await launchUrl(
        Uri.https('www.google.com', '/search', {
          'tbm': 'isch',
          'q': '$terms capa livro',
        }),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('Navegador indisponível');
      _message =
          'Salve a imagem da edição correta e volte para importar o arquivo.';
    } catch (_) {
      _message = 'Não foi possível abrir o navegador.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.enabled && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: available ? _import : null,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Importar arquivo'),
            ),
            if (widget.identity != null)
              TextButton.icon(
                onPressed: available ? _search : null,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Pesquisar capas no navegador'),
              ),
          ],
        ),
        if (_message case final message?)
          Semantics(liveRegion: true, child: Text(message)),
      ],
    );
  }
}
