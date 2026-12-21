import '../../data/rest_account_repository.dart';
import '../controllers/account_controller.dart';
import '../widgets/account_deletion_dialog.dart';

import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _name = TextEditingController();
  bool _automatic = false;
  late final AccountController _controller;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _controller = AccountController(
      RestAccountRepository(context.read<AcervoApi>()),
    );
    _controller.addListener(_refresh);
    _controller.load();
  }

  void _refresh() {
    if (!mounted) return;
    final loaded = _controller.loaded;
    if (!_loaded && loaded != null) {
      _loaded = true;
      _name.text = loaded.name;
      _automatic = loaded.automatic;
    }
    setState(() {});
  }

  Future<void> _deletion() async {
    final session = context.read<SessionController>();
    final owner = session.session?.user.id;
    if (owner == null ||
        await confirmAccountDeletion(context) != true ||
        !mounted ||
        session.session?.user.id != owner) {
      return;
    }
    await _controller.delete(() async {
      if (session.session?.user.id == owner) await session.signOut();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Conta e privacidade')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PageIntro(
              eyebrow: 'Sua conta',
              title: 'Conta e privacidade',
              description: 'Gerencie sua identidade, preferências e seus dados pessoais.',
              icon: Icons.manage_accounts_outlined,
            ),
            Text(context.watch<SessionController>().account ?? ''),
            const SizedBox(height: 16),
            if (_loaded) ...[
              TextField(
                controller: _name,
                enabled: !_controller.busy,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Nome no Social'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Gerar atividades de leitura'),
                subtitle: const Text(
                  'As atividades automáticas começam privadas.',
                ),
                value: _automatic,
                onChanged: _controller.busy
                    ? null
                    : (value) => setState(() => _automatic = value),
              ),
              FilledButton(
                onPressed: _controller.busy
                    ? null
                    : () => _controller.save(_name.text, _automatic),
                child: const Text('Salvar preferências'),
              ),
              const Divider(height: 34),
              OutlinedButton(
                onPressed: _controller.busy
                    ? null
                    : () => _controller.export((data) async {
                        await FileSaver.instance.saveFile(
                          name: 'meu-acervo-dados-da-conta',
                          bytes: data,
                          fileExtension: 'zip',
                          mimeType: MimeType.zip,
                        );
                      }),
                child: const Text('Exportar dados da conta'),
              ),
              TextButton(
                onPressed: _controller.busy ? null : _deletion,
                child: const Text('Excluir conta'),
              ),
            ] else if (!_controller.busy)
              OutlinedButton(
                onPressed: _controller.load,
                child: const Text('Tentar novamente'),
              ),
            if (_controller.busy) const LinearProgressIndicator(),
            if (_controller.message != null)
              Semantics(liveRegion: true, child: Text(_controller.message!)),
          ],
        ),
      ),
    ),
  );
}
