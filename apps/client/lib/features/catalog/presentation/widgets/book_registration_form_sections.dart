import 'package:material_ui/material_ui.dart';

/// Canonical order of the registration experience.
///
/// Context-specific widgets are injected into these slots. This keeps the
/// visitor flow as the presentation reference while allowing each context to
/// retain its own controllers and persistence.
class BookRegistrationFormSections extends StatelessWidget {
  const BookRegistrationFormSections({
    super.key,
    this.top,
    required this.cover,
    this.beforeIdentity,
    required this.identity,
    this.quantity,
    this.collection,
    required this.condition,
    this.shelf,
    required this.inventory,
    this.afterInventory,
    required this.footer,
  });

  final Widget? top;
  final Widget cover;
  final Widget? beforeIdentity;
  final Widget identity;
  final Widget? quantity;
  final Widget? collection;
  final Widget condition;
  final Widget? shelf;
  final Widget inventory;
  final Widget? afterInventory;
  final Widget footer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (top != null) top!,
      cover,
      if (beforeIdentity != null) beforeIdentity!,
      identity,
      if (quantity != null) quantity!,
      const SizedBox(height: 12),
      if (collection != null) collection!,
      const SizedBox(height: 10),
      condition,
      const SizedBox(height: 10),
      if (shelf != null) shelf!,
      inventory,
      if (afterInventory != null) afterInventory!,
      const SizedBox(height: 14),
      footer,
    ],
  );
}
