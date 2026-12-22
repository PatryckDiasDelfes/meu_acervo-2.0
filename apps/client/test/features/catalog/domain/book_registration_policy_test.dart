import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/domain/book_registration_policy.dart';

void main() {
  group('BookRegistrationPolicy', () {
    test('accepts the inclusive quantity boundaries', () {
      expect(BookRegistrationPolicy.validateQuantity('1'), isNull);
      expect(BookRegistrationPolicy.validateQuantity('1000'), isNull);
      expect(BookRegistrationPolicy.parseQuantity('1'), 1);
      expect(BookRegistrationPolicy.parseQuantity('1000'), 1000);
    });

    test('rejects values outside the allowed range', () {
      for (final value in ['0', '-1', '1001', '', '1.5', 'abc']) {
        expect(
          BookRegistrationPolicy.validateQuantity(value),
          isNotNull,
          reason: 'Value "$value" must be rejected.',
        );
      }
    });

    test('parseQuantity rejects invalid input instead of coercing it', () {
      expect(
        () => BookRegistrationPolicy.parseQuantity('1001'),
        throwsFormatException,
      );
    });
  });
}
