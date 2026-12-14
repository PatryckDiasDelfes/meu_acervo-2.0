String _markdownText(String text) => text.replaceAllMapped(
  RegExp(r'[\\`*_{}\[\]()<>#!|&~]'),
  (match) => '\\${match[0]}',
);

String epubAnnotationsMarkdown(String title, Iterable<Map> annotations) {
  final heading = _markdownText(title.replaceAll(RegExp(r'[\r\n]+'), ' '));
  final content = StringBuffer('# $heading\n\n');
  for (final annotation in annotations) {
    final text = (annotation['text'] as String? ?? '').trim();
    final note = (annotation['note'] as String? ?? '').trim();
    if (text.isEmpty && note.isEmpty) continue;
    final type = annotation['type'] == 'underline' ? 'Sublinhado' : 'Destaque';
    content.writeln('## $type\n');
    for (final line in text.split(RegExp(r'\r?\n'))) {
      if (text.isNotEmpty) content.writeln('> ${_markdownText(line)}');
    }
    if (note.isNotEmpty) {
      content.writeln('\n**Nota**');
      for (final line in note.split(RegExp(r'\r?\n'))) {
        content.writeln('> ${_markdownText(line)}');
      }
    }
    content.writeln();
  }
  return content.toString();
}
