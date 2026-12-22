import 'package:material_ui/material_ui.dart';

import '../../domain/book_registration_policy.dart';

/// Quantity input shared by visitor and authenticated registration.
class BookRegistrationQuantityField extends StatelessWidget {
  const BookRegistrationQuantityField({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: initialValue,
    decoration: const InputDecoration(labelText: 'Quantidade'),
    keyboardType: TextInputType.number,
    onChanged: onChanged,
    validator: (value) => BookRegistrationPolicy.validateQuantity(value ?? ''),
  );
}

/// Condition input shared by visitor and authenticated registration.
class BookRegistrationConditionField extends StatelessWidget {
  const BookRegistrationConditionField({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: key,
    initialValue: initialValue,
    maxLength: 80,
    decoration: const InputDecoration(labelText: 'Estado de conservação'),
    onChanged: onChanged,
  );
}
