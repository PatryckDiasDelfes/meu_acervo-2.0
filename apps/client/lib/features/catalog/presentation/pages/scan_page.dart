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
                if (done || !mounted) return;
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
          if (widget.batch) ...[
            Text(
              codes.isEmpty
                  ? 'Até 30 ISBNs diferentes'
                  : 'Último ISBN: ${codes.last}',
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
