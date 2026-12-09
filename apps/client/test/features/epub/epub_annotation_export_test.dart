import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_annotation_export.dart';

void main() {
  test('exporta destaques, sublinhados e notas como texto Markdown', () {
    final markdown = epubAnnotationsMarkdown('Livro #1', [
      {'text': 'Primeira linha\nSegunda linha', 'note': '<observação>'},
      {'type': 'underline', 'text': 'Outro trecho'},
    ]);

    expect(markdown, startsWith('# Livro \\#1\n'));
    expect(
      markdown,
      contains('## Destaque\n\n> Primeira linha\n> Segunda linha'),
    );
    expect(markdown, contains('**Nota**\n> \\<observação\\>'));
    expect(markdown, contains('## Sublinhado\n\n> Outro trecho'));
  });
}
