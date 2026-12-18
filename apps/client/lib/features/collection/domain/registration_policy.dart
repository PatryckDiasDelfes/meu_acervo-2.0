/// Domain rules for registering physical copies in a collection.
class RegistrationPolicy {
  const RegistrationPolicy._();

  static const int minimumQuantity = 1;
  static const int maximumQuantity = 1000;

  static String? validateQuantity(String value) {
    final quantity = int.tryParse(value);
    if (quantity == null ||
        quantity < minimumQuantity ||
        quantity > maximumQuantity) {
      return 'Informe uma quantidade entre 1 e 1.000.';
    }
    return null;
  }

  static int parseQuantity(String value) {
    final error = validateQuantity(value);
    if (error != null) throw FormatException(error, value);
    return int.parse(value);
  }
}
Formatted 1 file (0 changed) in 0.00 seconds.
