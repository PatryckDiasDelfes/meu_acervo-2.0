import 'package:material_ui/material_ui.dart';

class SignInPasswordField extends StatefulWidget {
  const SignInPasswordField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.creating,
    required this.submit,
  });
  final TextEditingController controller;
  final bool enabled, creating;
  final VoidCallback submit;

  @override
  State<SignInPasswordField> createState() => _SignInPasswordFieldState();
}

class _SignInPasswordFieldState extends State<SignInPasswordField> {
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    decoration: InputDecoration(
      labelText: 'Senha',
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
        onPressed: !widget.enabled
            ? null
            : () => setState(() => _obscurePassword = !_obscurePassword),
        icon: Icon(
          _obscurePassword
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
      ),
    ),
    obscureText: _obscurePassword,
    autofillHints: [
      widget.creating ? AutofillHints.newPassword : AutofillHints.password,
    ],
    onFieldSubmitted: (_) => widget.submit(),
    validator: (value) => (value ?? '').isEmpty ? 'Informe sua senha.' : null,
  );
}
