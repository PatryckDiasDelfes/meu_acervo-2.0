import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:meu_acervo/features/epub/domain/epub_annotation_export.dart';

/// Exporta anotações do leitor em Markdown, sem dependência de BuildContext.
class EpubReaderAnnotationExportService {
  const EpubReaderAnnotationExportService();

  Future<bool> export({
    required String bookId,
    required String title,
    required List<Map<String, dynamic>> annotations,
  }) async {
    try {
      await FileSaver.instance.saveFile(
        name: 'anotacoes-epub-$bookId',
        bytes: Uint8List.fromList(
          utf8.encode(epubAnnotationsMarkdown(title, annotations)),
        ),
        fileExtension: 'md',
        mimeType: MimeType.custom,
        customMimeType: 'text/markdown',
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
