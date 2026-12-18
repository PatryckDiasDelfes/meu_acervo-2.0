import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/data/local/copy_pages.dart';

void main() {
  test(
    'paginação retoma o cursor e invalida ao alternar filtros ou acervo',
    () {
      final pages = CopyPages();
      int scans = 0;
      final source =
          List<Row>.generate(
            300,
            (i) => {
              'id': i,
              'collection': i == 299 ? 'b' : 'a',
              'archived': i == 0,
              'shelf': 'Sala',
              'edition': {
                'title': 'Livro $i',
                'category': i.isEven ? 'm' : 'l',
                'id': '$i',
              },
            },
          ).map((r) {
            scans++;
            return r;
          });
      expect(pages.read(source, 'a', 0, 51).last['id'], 51);
      expect(scans, 52);
      expect(pages.read(source, 'a', 50, 51).first['id'], 51);
      expect(scans, 102);
      expect(pages.read(source, 'a', 0, 51).length, 51);
      expect(scans, 102);
      expect(pages.read(source, 'a', 0, 50, category: 'm').first['id'], 2);
      expect(pages.read(source, 'a', 0, 50, edition: '33').single['id'], 33);
      expect(pages.read(source, 'a', 0, 50, term: 'livro 299'), isEmpty);
      expect(pages.read(source, 'b', 0, 50, term: 'sala').single['id'], 299);
      pages.clear();
      expect(pages.read([], 'b', 0, 50, term: 'sala'), isEmpty);
    },
  );
}
