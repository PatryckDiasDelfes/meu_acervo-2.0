import 'package:meu_acervo/features/catalog/domain/book_registration_policy.dart';

/// Backwards-compatible facade for authenticated registration callers.
class RegistrationPolicy {
  const RegistrationPolicy._();

  static const int minimumQuantity = BookRegistrationPolicy.minimumQuantity;
  static const int maximumQuantity = BookRegistrationPolicy.maximumQuantity;

  static String? validateQuantity(String value) =>
      BookRegistrationPolicy.validateQuantity(value);

  static int parseQuantity(String value) =>
      BookRegistrationPolicy.parseQuantity(value);
}
