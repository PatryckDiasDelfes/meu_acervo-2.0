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
  String? _message;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    if (_password.text.length < 8) {
      setState(() => _message = 'Use pelo menos 8 caracteres.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<SessionController>().finishPasswordReset(
        _password.text,
      );
    } catch (_) {
      if (mounted) {
        _message =
            'Não foi possível salvar. Confira a senha ou solicite outro link.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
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
              description:
                  'Escolha uma nova senha para voltar a acessar sua biblioteca.',
              icon: Icons.lock_reset_outlined,
            ),
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(labelText: 'Nova senha'),
              onSubmitted: (_) => _save(),
            ),
            if (_message != null)
              Semantics(liveRegion: true, child: Text(_message!)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Salvar nova senha'),
            ),
            TextButton(
              onPressed: _busy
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
