import 'package:material_ui/material_ui.dart';

/// Shared visual frame for visitor and authenticated book registration.
///
/// The caller owns its state, validation and persistence. This widget only
/// provides the common page shell so both registration contexts keep the same
/// navigation and safe-area behavior without sharing storage.
class BookRegistrationFormLayout extends StatelessWidget {
  const BookRegistrationFormLayout({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: body,
  );
}
