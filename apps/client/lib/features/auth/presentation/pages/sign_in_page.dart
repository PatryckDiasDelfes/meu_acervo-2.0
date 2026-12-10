import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _loading = false;
  String? _message;

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    final auth = context.read<SessionController>();
    setState(() {
      _loading = true;
      _message = null;
    });

    try {
      if (_creating) {
        final signedIn = await auth.signUp(_email.text.trim(), _password.text);
        if (mounted && !signedIn) {
          setState(() {
            _message = 'Confirme seu e-mail antes de entrar.';
            _creating = false;
          });
        }
      } else {
        await auth.signIn(_email.text.trim(), _password.text);
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(
          () => _message = switch (error.code) {
            'invalid_credentials' => 'E-mail ou senha inválidos.',
            'email_not_confirmed' => 'Confirme seu e-mail antes de entrar.',
            'user_already_exists' => 'Já existe uma conta com este e-mail.',
            'weak_password' => 'Use uma senha mais forte.',
            _ => 'Não foi possível acessar sua conta. Tente novamente.',
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Não foi possível conectar. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _recover() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _message = 'Informe seu e-mail para recuperar a senha.');
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      await context.read<SessionController>().sendPasswordReset(email);
      if (mounted) {
        _message =
            'Se houver uma conta para este e-mail, você receberá um link.';
      }
    } catch (_) {
      if (mounted) {
        _message = 'Não foi possível solicitar o link. Tente novamente.';
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const PageIntro(
                            eyebrow: 'Bem-vindo',
                            title: 'Seu universo literário',
                            description:
                                'Entre ou crie sua conta para manter sua biblioteca conectada.',
                            icon: Icons.auto_stories_outlined,
                          ),
                          const SizedBox(height: 28),
                          TextFormField(
                            controller: _email,
                            enabled: !_loading,
                            decoration: const InputDecoration(
                              labelText: 'E-mail',
                            ),
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                (value ?? '').trim().contains('@')
                                ? null
                                : 'Informe um e-mail válido.',
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            enabled: !_loading,
                            decoration: const InputDecoration(
                              labelText: 'Senha',
                            ),
                            obscureText: true,
                            autofillHints: [
                              _creating
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            onFieldSubmitted: (_) => _submit(),
                            validator: (value) => (value ?? '').isEmpty
                                ? 'Informe sua senha.'
                                : null,
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: 12),
                            Semantics(liveRegion: true, child: Text(_message!)),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: Text(
                              _loading
                                  ? 'Aguarde…'
                                  : (_creating ? 'Criar conta' : 'Entrar'),
                            ),
                          ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => context.go('/acervo-local'),
                            child: const Text('Continuar sem conta'),
                          ),
                          if (!_creating)
                            TextButton(
                              onPressed: _loading ? null : _recover,
                              child: const Text('Esqueci minha senha'),
                            ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() {
                                    _creating = !_creating;
                                    _message = null;
                                  }),
                            child: Text(
                              _creating
                                  ? 'Já tenho conta'
                                  : 'Quero criar uma conta',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
