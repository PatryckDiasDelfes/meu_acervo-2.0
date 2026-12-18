import '../widgets/sign_in_password_field.dart';
import '../controllers/auth_form_controller.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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

  late final AuthFormController _auth;

  @override
  void initState() {
    super.initState();
    _auth = AuthFormController(context.read<SessionController>())
      ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  void _submit() {
    if (_form.currentState!.validate()) {
      _auth.submit(_email.text, _password.text);
    }
  }

  @override
  void dispose() {
    _auth.dispose();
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
                            eyebrow: _auth.creating
                                ? 'Faça parte'
                                : 'Bem-vindo',
                            title: _auth.creating
                                ? 'Crie seu espaço literário'
                                : 'Seu universo literário',
                            description: _auth.creating
                                ? 'Crie sua conta para acompanhar sua leitura e manter seu acervo conectado.'
                                : 'Entre na sua conta para acessar sua biblioteca em todos os seus dispositivos.',
                            icon: Icons.auto_stories_outlined,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _auth.busy ? null : _auth.google,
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
                            enabled: !_auth.busy,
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
                          SignInPasswordField(
                            controller: _password,
                            enabled: !_auth.busy,
                            creating: _auth.creating,
                            submit: _submit,
                          ),
                          if (_auth.message != null) ...[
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
                                  _auth.message!,
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _auth.busy ? null : _submit,
                            child: Text(
                              _auth.busy
                                  ? 'Aguarde…'
                                  : (_auth.creating ? 'Criar conta' : 'Entrar'),
                            ),
                          ),
                          if (!_auth.creating)
                            Align(
                              alignment: Alignment.center,
                              child: TextButton(
                                onPressed: _auth.busy
                                    ? null
                                    : () => _auth.recover(_email.text),
                                child: const Text('Esqueci minha senha'),
                              ),
                            ),
                          TextButton(
                            onPressed: _auth.busy ? null : _auth.toggleMode,
                            child: Text(
                              _auth.creating
                                  ? 'Já tenho conta · Entrar'
                                  : 'Ainda não tenho conta · Criar conta',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _auth.busy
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
