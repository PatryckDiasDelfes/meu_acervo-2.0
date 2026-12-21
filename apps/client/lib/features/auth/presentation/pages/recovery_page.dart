import '../controllers/auth_form_controller.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key});

  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  final _password = TextEditingController();
  late final AuthFormController _auth;

  @override
  void initState() {
    super.initState();
    _auth = AuthFormController(context.read<SessionController>())
      ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _auth.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Redefinir senha')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            const PageIntro(
              eyebrow: 'Segurança da conta',
              title: 'Redefinir senha',
              description: 'Escolha uma nova senha para voltar a acessar sua biblioteca.',
              icon: Icons.lock_reset_outlined,
            ),
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_auth.busy,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(labelText: 'Nova senha'),
              onSubmitted: (_) => _auth.reset(_password.text),
            ),
            if (_auth.message != null)
              Semantics(liveRegion: true, child: Text(_auth.message!)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _auth.busy ? null : () => _auth.reset(_password.text),
              child: const Text('Salvar nova senha'),
            ),
            TextButton(
              onPressed: _auth.busy
                  ? null
                  : context.read<SessionController>().signOut,
              child: const Text('Sair'),
            ),
          ],
        ),
      ),
    ),
  );
}
