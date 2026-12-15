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
  bool _obscurePassword = true;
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

  Future<void> _signInWithGoogle() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final started = await context
          .read<SessionController>()
          .signInWithGoogle();
      if (mounted && !started) {
        setState(
          () => _message =
              'Não foi possível iniciar o acesso com Google. Tente novamente.',
        );
      }
    } on AuthException catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Login Google indisponível. Verifique a configuração OAuth do projeto.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Não foi possível iniciar o acesso com Google. Tente novamente.',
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
        setState(
          () => _message =
              'Se houver uma conta para este e-mail, você receberá um link.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Não foi possível solicitar o link. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleMode() {
    setState(() {
      _creating = !_creating;
      _message = null;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
                          PageIntro(
                            eyebrow: _creating ? 'Faça parte' : 'Bem-vindo',
                            title: _creating
                                ? 'Crie seu espaço literário'
                                : 'Seu universo literário',
                            description: _creating
                                ? 'Crie sua conta para acompanhar sua leitura e manter seu acervo conectado.'
                                : 'Entre na sua conta para acessar sua biblioteca em todos os seus dispositivos.',
                            icon: Icons.auto_stories_outlined,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _loading ? null : _signInWithGoogle,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'G',
                                  style: TextStyle(
                                    color: colors.onSurface,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text('Continuar com Google'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Divider(color: colors.outlineVariant),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  'ou use seu e-mail',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Expanded(
                                child: Divider(color: colors.outlineVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _email,
                            enabled: !_loading,
                            decoration: const InputDecoration(
                              labelText: 'E-mail',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                (value ?? '').trim().contains('@')
                                ? null
                                : 'Informe um e-mail válido.',
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            enabled: !_loading,
                            decoration: InputDecoration(
                              labelText: 'Senha',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Mostrar senha'
                                    : 'Ocultar senha',
                                onPressed: _loading
                                    ? null
                                    : () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            obscureText: _obscurePassword,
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
                            const SizedBox(height: 14),
                            Semantics(
                              liveRegion: true,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colors.errorContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _message!,
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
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
                          if (!_creating)
                            Align(
                              alignment: Alignment.center,
                              child: TextButton(
                                onPressed: _loading ? null : _recover,
                                child: const Text('Esqueci minha senha'),
                              ),
                            ),
                          TextButton(
                            onPressed: _loading ? null : _toggleMode,
                            child: Text(
                              _creating
                                  ? 'Já tenho conta · Entrar'
                                  : 'Ainda não tenho conta · Criar conta',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _loading
                                ? null
                                : () => context.go('/acervo-local'),
                            icon: const Icon(Icons.phone_android),
                            label: const Text('Continuar sem conta'),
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
