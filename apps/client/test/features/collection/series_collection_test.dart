import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/domain/entities/series_collection.dart';

Edition edition({
  required String id,
  required String workId,
  required String title,
  EditorialFormat format = EditorialFormat.standard,
  int? start,
  int? end,
  String? volume,
}) => Edition(
  id: id,
  title: title,
  workId: workId,
  category: Category.manga,
  label: 'Edição',
  editorialFormat: format,
  originalVolumeStart: start,
  originalVolumeEnd: end,
  volumeNumber: volume,
);

Copy copy(String id, Edition edition, {String series = ''}) =>
    Copy(id: id, ordinal: 1, quantity: 1, edition: edition, series: series);

void main() {
  test('agrupa edições da mesma obra sem fundir exemplares', () {
    final first = edition(
      id: 'edition-1',
      workId: 'one-piece',
      title: 'One Piece',
      start: 1,
      end: 3,
      format: EditorialFormat.threeInOne,
    );
    final second = edition(
      id: 'edition-2',
      workId: 'one-piece',
      title: 'One Piece',
      start: 4,
      end: 6,
      format: EditorialFormat.threeInOne,
    );

    final groups = SeriesCollection.fromCopies([
      copy('copy-1', first),
      copy('copy-2', first),
      copy('copy-3', second),
    ]);

    expect(groups, hasLength(1));
    expect(groups.single.physicalCopyCount, 3);
    expect(groups.single.editionCount, 2);
    expect(groups.single.coveredOriginalVolumes, {1, 2, 3, 4, 5, 6});
    expect(groups.single.gaps, isEmpty);
  });

  test('identifica lacunas sem contar duas vezes volumes repetidos', () {
    final first = edition(
      id: 'edition-1',
      workId: 'series',
      title: 'Série',
      start: 1,
      end: 2,
    );
    final third = edition(
      id: 'edition-3',
      workId: 'series',
      title: 'Série',
      start: 4,
      end: 4,
    );

    final group = SeriesCollection.fromCopies([
      copy('copy-1', first),
      copy('copy-2', first),
      copy('copy-3', third),
    ]).single;

    expect(group.coveredOriginalVolumes, {1, 2, 4});
    expect(group.gaps, [3]);
  });

  test('remix e especiais não entram na cobertura sequencial', () {
    final remix = edition(
      id: 'remix',
      workId: 'series',
      title: 'Série',
      format: EditorialFormat.remix,
      start: 1,
      end: 3,
    );
    final omnibus = edition(
      id: 'omnibus',
      workId: 'series',
      title: 'Série',
      format: EditorialFormat.omnibus,
      start: 4,
      end: 6,
    );

    final group = SeriesCollection.fromCopies([
      copy('copy-remix', remix),
      copy('copy-omnibus', omnibus),
    ]).single;

    expect(group.coveredOriginalVolumes, {4, 5, 6});
    expect(group.specialFormatCopies, 1);
    expect(group.unclassifiedCopies, 0);
  });

  test('intervalo editorial incompleto fica sem classificação', () {
    final incomplete = edition(
      id: 'edition',
      workId: 'series',
      title: 'Série',
      format: EditorialFormat.threeInOne,
      start: 1,
    );

    final group = SeriesCollection.fromCopies([copy('copy', incomplete)])
        .single;

    expect(group.coveredOriginalVolumes, isEmpty);
    expect(group.unclassifiedCopies, 1);
  });

  test('usa o rótulo manual de série quando workId não existe', () {
    final editionA = edition(
      id: 'edition-a',
      workId: '',
      title: 'Mesmo título',
    );
    final editionB = edition(
      id: 'edition-b',
      workId: '',
      title: 'Mesmo título',
    );
    final groups = SeriesCollection.fromCopies([
      copy('copy-a', editionA, series: 'Saga Manual'),
      copy('copy-b', editionB, series: ' SAGA MANUAL '),
      copy('copy-c', edition(id: 'edition-c', workId: '', title: 'Outro')),
    ]);
    expect(groups, hasLength(2));
    expect(
      groups.firstWhere((group) => group.physicalCopyCount == 2).copies,
      hasLength(2),
    );
  });

  test('obras diferentes permanecem em grupos separados', () {
    final groups = SeriesCollection.fromCopies([
      copy(
        'copy-1',
        edition(
          id: 'edition-1',
          workId: 'work-a',
          title: 'A',
          start: 1,
          end: 1,
        ),
      ),
      copy(
        'copy-2',
        edition(
          id: 'edition-2',
          workId: 'work-b',
          title: 'B',
          start: 1,
          end: 1,
        ),
      ),
    ]);

    expect(groups.map((group) => group.workId), ['work-a', 'work-b']);
  });

  test('agrupa somente pela identidade canônica, sem inferir pelo título', () {
    final sameWork = SeriesCollection.fromCopies([
      copy('copy-1', edition(id: 'edition-1', workId: 'work-x', title: 'Obra')),
      copy('copy-2', edition(id: 'edition-2', workId: 'work-x', title: 'Obra')),
    ]);
    expect(sameWork, hasLength(1));
    expect(sameWork.single.physicalCopyCount, 2);

    final unknownWorks = SeriesCollection.fromCopies([
      copy(
        'copy-3',
        edition(id: 'edition-3', workId: '', title: 'Mesmo título'),
      ),
      copy(
        'copy-4',
        edition(id: 'edition-4', workId: '', title: 'Mesmo título'),
      ),
    ]);
    expect(unknownWorks, hasLength(2));
  });
}
