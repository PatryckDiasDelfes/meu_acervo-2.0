import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../catalog/data/book_lookup.dart';

Future<List<String>> readCover(String path) async {
  final engine = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result = await engine.processImage(InputImage.fromFilePath(path));
    final lines = [
      for (final block in result.blocks)
        for (final line in block.lines) line,
    ];
    lines.sort((a, b) => b.boundingBox.height.compareTo(a.boundingBox.height));
    return lines
        .map((e) => e.text.trim())
        .where((s) => s.isNotEmpty && s.length <= 200)
        .toSet()
        .take(25)
        .toList();
  } finally {
    await engine.close();
  }
}

String? printedCode(String line) {
  final raw = line.replaceFirst(
    RegExp(r'^ISBN(?:-1[03])?[: ]*', caseSensitive: false),
    '',
  );
  return validIsbn(raw);
}
