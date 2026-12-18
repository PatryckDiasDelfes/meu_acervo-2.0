import 'package:meu_acervo/features/guest_library/data/backup.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/guest_library/data/sheet.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/application/controllers/collector_controller.dart';

void main() {
  test(
    '50 mil livros em blocos, restauração íntegra e prévia parcial explícita',
    () async {
      final books = List.generate(
        50000,
        (i) => GuestCopy(
          id: '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
          title: 'Livro de teste $i',
          author: 'Autora de teste',
          location: 'Estante 1',
          isbn: '9780306406157',
        ),
      );
      final bytes = await exportBackup(books);
      expect(bytes.length, greaterThan(5000000));
      final restored = parseSheet(('acervo.json', bytes));
      expect(restored.length, 50000);
      expect(restored.last.toJson(), books.last.toJson());
      final damaged = utf8.encode(
        utf8.decode(bytes).replaceFirst('Livro de teste 750', 'Alterado'),
      );
      final preview = previewSheet(('acervo.json', damaged));
      expect(preview.rejected, 500);
      expect(preview.books.length, 49500);
      expect(preview.books[500].id, books[1000].id);
    },
  );
  test('importa CSV sem perder zeros, restaura lixeira e evita duplicidade no JSON', () async {
    final books = parseSheet((
      'livros.csv',
      utf8.encode('Título;Autor;ISBN;Estante\nTeste;Ana;080442957X;Sala'),
    ));
    final backup = await exportBackup(books);
    expect(parseSheet(('copia.json', backup)).single.title, 'Teste');
    final broken = utf8.encode(
      utf8.decode(backup).replaceFirst('Teste', 'Outro'),
    );
    expect(() => parseSheet(('copia.json', broken)), throwsFormatException);
    expect(books.single.isbn, '080442957X');
    final box = await Hive.openBox<String>('collector', bytes: Uint8List(0));
    addTearDown(box.close);
    final lib = GuestLibrary(() async => box);
    expect(await lib.importBooks('snapshot', books), 1);
    expect(
      await lib.importBooks(
        'snapshot',
        parseSheet(('backup.json', utf8.encode(lib.export(books)))),
      ),
      0,
    );
    await lib.remove(books.single.id);
    expect(await lib.load(), isEmpty);
    await lib.restore('snapshot', books.single.id);
    expect((await lib.load()).single.title, 'Teste');
  });
  test('lê XLSX com coluna vazia', () {
    final zip = Archive()
      ..addFile(
        ArchiveFile.string(
          'xl/worksheets/sheet1.xml',
          '<worksheet><sheetData><row><c r="A1" t="inlineStr"><is><t>Título</t></is></c><c r="C1" t="inlineStr"><is><t>Autor</t></is></c></row><row><c r="A2"><v>Um</v></c><c r="C2"><v>Ana</v></c></row></sheetData></worksheet>',
        ),
      );
    final list = parseSheet((
      'planilha.xlsx',
      Uint8List.fromList(ZipEncoder().encode(zip)),
    ));
    expect(list.single.author, 'Ana');
  });
  test(
    'conferência por ISBN equivalente e filtro em 50 mil exemplares',
    () async {
      final items = List.generate(
        50000,
        (i) => GuestCopy(
          id: '$i',
          title: 'Livro $i',
          author: 'Ana',
          location: 'Sala',
          isbn: i < 2 ? '080442957X' : '',
        ),
      );
      final c = CollectorController(items, (_) async {});
      expect(c.index['9780804429573'], hasLength(2));
      expect(c.matches('', 'Duplicados'), hasLength(2));
      await c.update({'tag:4': 'Raro', 'seen:4': true});
      expect(c.matches('raro sala', 'Todos').single.id, '4');
      expect(c.matches('raro', 'Pendentes'), isEmpty);
    },
  );
  test(
    'persiste ordem manual e remoção de desejo mantendo outros dados',
    () async {
      final books = [
        for (final id in ['a', 'b'])
          GuestCopy(id: id, title: id, author: '', location: ''),
      ];
      String? saved;
      final collector = CollectorController(books, (value) async {
        saved = value;
      });
      await collector.update({
        'wishes': ['A', 'B'],
        'filter': 'Sala',
      });
      await collector.reorder(books, 1, 0);
      await collector.removeWish(0);
      final reopened = CollectorController(books, (_) async {})..load(saved);
      expect(reopened.matches('', 'Minha ordem').map((book) => book.id), [
        'b',
        'a',
      ]);
      expect(reopened.wishes, ['B']);
      expect(reopened.filter, 'Sala');
    },
  );
}
