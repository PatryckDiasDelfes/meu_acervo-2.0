import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/book_lookup.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key, this.batch = false});
  final bool batch;
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final codes = <String>{};
  bool done = false;
  final camera = MobileScannerController(
    formats: [BarcodeFormat.ean13],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  Future<void> typeCodes() async {
    var raw = '';
    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.batch ? 'Um ISBN por linha' : 'Digitar ISBN'),
        scrollable: true,
        content: TextField(
          maxLines: widget.batch ? 6 : 1,
          maxLength: widget.batch ? 700 : 32,
          onChanged: (s) => raw = s,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Incluir'),
          ),
        ],
      ),
    );
    if (!mounted || submit != true || done) return;
    final parsed = raw.trim().split(RegExp(r'[\n,;]+')).map(validIsbn).toList();
    final next = {...codes, ...parsed.whereType<String>()};
    if (parsed.contains(null) || next.length > (widget.batch ? 30 : 1)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Confira os ISBNs e o limite de códigos.'),
        ),
      );
      return;
    }
    setState(() => codes.addAll(next));
    if (!widget.batch) finish();
  }

  void finish() {
    if (done) return;
    done = true;
    Navigator.pop(context, codes.toList());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.batch ? 'Digitalizar lote' : 'Ler ISBN')),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Aponte para o código de barras ISBN. Apenas códigos válidos serão incluídos.',
            ),
          ),
          Expanded(
            child: MobileScanner(
              controller: camera,
              errorBuilder: (_, _) => const Center(
                child: Text(
                  'Câmera indisponível. Confira a permissão ou volte e digite o ISBN.',
                ),
              ),
              onDetect: (capture) {
                if (done ||
                    !mounted ||
                    ModalRoute.of(context)?.isCurrent != true) {
                  return;
                }
                for (final barcode in capture.barcodes) {
                  final isbn = validIsbn(barcode.rawValue ?? '');
                  if (isbn == null || !codes.add(isbn)) continue;
                  if (!widget.batch || codes.length >= 30) {
                    finish();
                    return;
                  }
                  setState(() {});
                }
              },
            ),
          ),
          TextButton.icon(
            onPressed: typeCodes,
            icon: const Icon(Icons.keyboard),
            label: Text(
              widget.batch ? 'Digitar ou colar ISBNs' : 'Digitar ISBN',
            ),
          ),
          if (widget.batch) ...[
            Text(
              codes.isEmpty
                  ? 'Até 30 ISBNs diferentes'
                  : 'Último ISBN: ${codes.last}',
            ),
            if (codes.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => codes.remove(codes.last)),
                child: const Text('Desfazer última inclusão'),
              ),
            FilledButton(
              onPressed: codes.isEmpty ? null : finish,
              child: Text('Revisar lote (${codes.length})'),
            ),
          ],
        ],
      ),
    ),
  );
}

Future<List<String>?> scanBooks(BuildContext context, {bool batch = false}) =>
    Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => ScanPage(batch: batch)),
    );
