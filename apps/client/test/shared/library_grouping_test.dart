import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/shared/domain/library_grouping.dart';

void main() {
  test('usa workId canônico antes de série manual', () {
    expect(
      LibraryGrouping.key(workId: ' WORK-1 ', series: 'Saga', editionId: 'e1'),
      'work:work-1',
    );
  });

  test('usa série manual normalizada quando workId não existe', () {
    expect(
      LibraryGrouping.key(series: '  SAGA ', editionId: 'e1'),
      'series:saga',
    );
  });

  test('mantém edições isoladas quando não há identidade de obra', () {
    expect(LibraryGrouping.key(editionId: 'e1'), 'edition:e1');
    expect(LibraryGrouping.key(editionId: 'e2'), 'edition:e2');
  });

  test('agrupa sem fundir ou perder exemplares', () {
    final groups = LibraryGrouping.groupBy([
      'c1',
      'c2',
      'c3',
    ], (id) => id == 'c3' ? 'work:b' : 'work:a');
    expect(groups['work:a'], ['c1', 'c2']);
    expect(groups['work:b'], ['c3']);
    expect(groups.values.expand((items) => items).length, 3);
  });
}
