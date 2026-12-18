import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/contributions/domain/editorial_input.dart';

void main() {
  test('abrangência aceita campos vazios ou um intervalo ordenado', () {
    expect(parseOriginalVolumes('', ' '), (start: null, end: null));
    expect(parseOriginalVolumes(' 1 ', '3'), (start: 1, end: 3));
    expect(parseOriginalVolumes('4', '4'), (start: 4, end: 4));
  });
  test(
    'abrangência rejeita intervalo parcial ou fora dos limites do banco',
    () {
      for (final (start, end) in [
        ('1', ''),
        ('3', '1'),
        ('0', '1'),
        ('x', '1'),
        ('1', '2147483648'),
      ]) {
        expect(parseOriginalVolumes(start, end), isNull);
      }
    },
  );
}
