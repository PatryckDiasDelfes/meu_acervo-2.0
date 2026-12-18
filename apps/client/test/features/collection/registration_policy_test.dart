import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/domain/registration_policy.dart';

void main() {
  group('RegistrationPolicy', () {
    test('accepts the inclusive quantity boundaries', () {
      expect(RegistrationPolicy.validateQuantity('1'), isNull);
      expect(RegistrationPolicy.validateQuantity('1000'), isNull);
      expect(RegistrationPolicy.parseQuantity('1'), 1);
      expect(RegistrationPolicy.parseQuantity('1000'), 1000);
    });

    test('rejects non-numeric, zero, negative and excessive quantities', () {
      for (final value in ['', 'abc', '0', '-1', '1001']) {
        expect(
          RegistrationPolicy.validateQuantity(value),
          isNotNull,
          reason: 'value=$value',
        );
        expect(
          () => RegistrationPolicy.parseQuantity(value),
          throwsFormatException,
          reason: 'value=$value',
        );
      }
    });
  });
}
Formatted 1 file (0 changed) in 0.00 seconds.
