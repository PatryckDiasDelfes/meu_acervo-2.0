import 'backup.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';

import '../../catalog/data/book_lookup.dart';
import 'guest_library.dart';

const invalidSheet = FormatException(
  'Confira o arquivo e os cabeçalhos. Use Título, Autor, ISBN e Estante.',
);
List<GuestCopy> parseSheet((String, Uint8List) input) {
  final result = previewSheet(input);
  if (result.rejected > 0) {
    throw const FormatException('Backup parcialmente corrompido.');
  }
  return result.books;
}

int importLimit(String name) =>
    name.toLowerCase().endsWith('.json') ? maxBackupBytes : 5000000;

ImportPreview previewSheet((String, Uint8List) input) {
  final (name, bytes) = input;
  if (bytes.length > importLimit(name)) throw invalidSheet;
  if (name.endsWith('.json')) {
    final data = jsonDecode(utf8.decode(bytes));
    if (data is Map<String, dynamic> &&
        data['format'] == 'meu-acervo-visitante' &&
        const {2, 3}.contains(data['version'])) {
      return decodeBlocks(data);
    }
    if (data['format'] != 'meu-acervo-visitante' || data['version'] != 1) {
      throw invalidSheet;
    }
    final copies = data['copies'] as List;
    if (copies.length > maxBackupCopies) throw invalidSheet;
    if (data.containsKey('sha256') && data['sha256'] != backupDigest(copies)) {
      throw const FormatException('O conteúdo do backup foi alterado.');
    }
    final items = copies.map((e) => GuestCopy.fromJson(e)).toList();
    if (items.any((e) => e.title.trim().isEmpty || e.id.isEmpty)) {
      throw invalidSheet;
    }
    return (books: items, rejected: 0, covers: const {});
  }
  return (books: _spreadsheet(name, bytes), rejected: 0, covers: const {});
}

List<GuestCopy> _spreadsheet(String name, Uint8List bytes) {
  final rows = name.endsWith('.xlsx') ? _xlsx(bytes) : _csv(bytes);
  if (rows.isEmpty || rows.length > 50001) throw invalidSheet;
  final header = rows.first
      .map((s) => s.trim().toLowerCase().replaceAll('í', 'i'))
      .toList();
  if (!header.contains('titulo')) throw invalidSheet;
  final out = <GuestCopy>[];
  for (final row in rows.skip(1)) {
    if (row.every((v) => v.trim().isEmpty)) continue;
    String field(String key) {
      final i = header.indexOf(key);
      final text = i < 0 || i >= row.length ? '' : row[i].trim();
      if (text.length > 200) throw invalidSheet;
      return text;
    }

    final title = field('titulo'), isbn = field('isbn');
    if (title.isEmpty || isbn.isNotEmpty && validIsbn(isbn) == null) {
      throw invalidSheet;
    }
    out.add(
      GuestCopy(
        id: const Uuid().v4(),
        title: title,
        author: field('autor'),
        isbn: validIsbn(isbn) ?? '',
        location: field('estante'),
      ),
    );
  }
  return out;
}

List<List<String>> _csv(Uint8List data) {
  final text = utf8
      .decode(data)
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  final sep = text.split('\n').first.contains(';') ? ';' : ',';
  return CsvToListConverter(
    fieldDelimiter: sep,
    eol: '\n',
    shouldParseNumbers: false,
    allowInvalid: false,
  ).convert<String>(text);
}

List<List<String>> _xlsx(Uint8List data) {
  final dir = ZipDirectory()..read(InputMemoryStream(data), verify: true);
  if (dir.fileHeaders.length > 300) throw invalidSheet;
  XmlDocument? read(String path) {
    final f = dir.fileHeaders
        .where((e) => e.file?.filename == path)
        .firstOrNull
        ?.file;
    if (f == null) return null;
    if (f.uncompressedSize > 8000000 || f.uncompressedSize < 0) {
      throw invalidSheet;
    }
    f.verify = true;
    f.throwOnError = true;
    final text = utf8.decode(f.getStream().toUint8List());
    if (text.contains('<!DOCTYPE')) throw invalidSheet;
    return XmlDocument.parse(text);
  }

  final strings =
      read('xl/sharedStrings.xml')
          ?.findAllElements('si')
          .map((e) => e.innerText)
          .toList() ??
      [];
  final sheet = read('xl/worksheets/sheet1.xml');
  if (sheet == null) throw invalidSheet;
  final rows = <List<String>>[];
  for (final row in sheet.findAllElements('row')) {
    final fields = <String>[];
    for (final cell in row.findElements('c')) {
      final col = RegExp('^[A-Z]+')
          .firstMatch(cell.getAttribute('r') ?? '')
          ?.group(0);
      if (col == null || col.length != 1) continue;
      final i = col.codeUnitAt(0) - 65;
      while (fields.length <= i) {
        fields.add('');
      }
      final v =
          cell.getElement('v')?.innerText ??
          cell.getElement('is')?.innerText ??
          '';
      fields[i] = cell.getAttribute('t') == 's' ? strings[int.parse(v)] : v;
    }
    rows.add(fields);
  }
  return rows;
}
