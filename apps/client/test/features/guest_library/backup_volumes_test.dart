import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/backup.dart';
import 'package:meu_acervo/features/guest_library/data/backup_files.dart';
import 'package:meu_acervo/features/guest_library/data/sheet.dart';

void main() {
  test(
    'backup preserva moedas por valor e restaura registros em BRL',
    () async {
      final bytes = await exportBackup(const [
        GuestCopy(id: 'old', title: 'Real', author: '', location: ''),
        GuestCopy(
          id: 'new',
          title: 'Dólar',
          publisher: 'Editora de teste',
          editionLabel: '2ª edição',
          author: '',
          location: '',
          inventory: Inventory(paid: 123450, paidCurrency: BookCurrency.usd),
        ),
      ]);
      final restored = parseSheet(('acervo.json', bytes));
      expect(restored[0].inventory.paidCurrency, BookCurrency.brl);
      expect(restored[1].inventory.paidCurrency, BookCurrency.usd);
      expect(restored[1].inventory.valueCurrency, BookCurrency.brl);
      expect(restored[1].inventory.paid, 123450);
      expect(restored[1].publisher, 'Editora de teste');
      expect(restored[1].editionLabel, '2ª edição');
    },
  );

  test(
    'acervo acumulado de 50001 exemplares volta sem duplicação em duas partes',
    () async {
      final box = await Hive.openBox<String>('source', bytes: Uint8List(0));
      final destination = await Hive.openBox<String>(
        'target',
        bytes: Uint8List(0),
      );
      addTearDown(box.close);
      addTearDown(destination.close);
      final lib = GuestLibrary(() async => box);
      final restored = GuestLibrary(() async => destination);
      await lib.save(title: 'Original', author: 'A', location: '');
      final rows = List.generate(
        50000,
        (i) =>
            GuestCopy(id: '$i', title: 'Livro $i', author: 'A', location: ''),
      );
      expect(await lib.importBooks('snapshot', rows), 50000);
      final all = await lib.load();
      final names = <String>[];
      final result = await saveBackupFiles(
        'teste',
        all,
        writer: (name, bytes) async {
          names.add(name);
          expect(bytes.length, lessThanOrEqualTo(maxBackupBytes));
          final items = parseSheet(('$name.json', bytes));
          expect(await restored.importBooks('snapshot', items), items.length);
          return name;
        },
      );
      expect(result, contains('2 partes'));
      expect(names.first, endsWith('parte-001'));
      expect(names.last, endsWith('parte-002'));
      final copies = await restored.load();
      expect(copies.map((c) => c.id), orderedEquals(all.map((c) => c.id)));
      var saved = 0;
      final failure = await saveBackupFiles(
        'teste',
        all,
        writer: (name, bytes) async {
          if (++saved == 2) throw Exception('disk full');
          return name;
        },
      );
      expect(failure, contains('Backup incompleto'));
      expect(failure, contains('parte 2'));
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );

  test('divide pelo tamanho e preserva cada registro', () async {
    final books = List.generate(
      20,
      (i) => GuestCopy(id: '$i', title: 'á' * 100, author: 'A', location: ''),
    );
    final volumes = await backupVolumes(books, byteLimit: 1200).toList();
    expect(volumes.length, greaterThan(1));
    expect(volumes.every((v) => v.length <= 1200), isTrue);
    expect(
      volumes.expand((v) => parseSheet(('p.json', v))).map((c) => c.id),
      orderedEquals(books.map((c) => c.id)),
    );
  });
  test('cancelamento e falha de gravação não anunciam sucesso', () async {
    expect(
      await saveBackupFiles('a', [], writer: (_, _) async => null),
      contains('cancelada'),
    );
    expect(
      await saveBackupFiles('a', [], writer: (_, _) async => ''),
      contains('não confirmou'),
    );
  });
}
