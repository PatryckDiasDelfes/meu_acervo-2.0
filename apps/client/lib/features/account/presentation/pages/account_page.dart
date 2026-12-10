import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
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
  bool _busy = true;
  bool _loaded = false;
  String? _message;

  AcervoApi get _api => context.read<AcervoApi>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _run(() async {
    final api = _api;
    final profile = await api.request('social/preferences') as Map;
    if (!mounted) return;
    _name.text = profile['displayName'] as String;
    _automatic = profile['automatic'] == true;
    _loaded = true;
  });

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on LibraryFailure catch (error) {
      _message = error.message;
    } catch (_) {
      _message = 'Não foi possível concluir. Tente novamente.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        var confirmation = '';
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Excluir a conta definitivamente?'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Você perderá todo o conteúdo da conta, incluindo acervos, capas, leituras, mascote, publicações e acesso Premium. Esta ação é irreversível. Exporte seus dados antes de continuar. Se houver assinatura, cancele a renovação primeiro.',
                ),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Digite EXCLUIR para confirmar',
                  ),
                  onChanged: (value) =>
                      setDialogState(() => confirmation = value.trim()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => context.pop(false),
                child: const Text('Voltar'),
              ),
              FilledButton(
                onPressed: confirmation == 'EXCLUIR'
                    ? () => context.pop(true)
                    : null,
                child: const Text('Excluir definitivamente'),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || confirmed != true) return;
    await _run(() async {
      final session = context.read<SessionController>();
      await _api.request('account/deletion', body: {'confirmation': 'EXCLUIR'});
      await session.signOut();
    });
  }

  @override
  void dispose() {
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
              description:
                  'Gerencie sua identidade, preferências e seus dados pessoais.',
              icon: Icons.manage_accounts_outlined,
            ),
            Text(context.watch<SessionController>().account ?? ''),
            const SizedBox(height: 16),
            if (_loaded) ...[
              TextField(
                controller: _name,
                enabled: !_busy,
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
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _automatic = value),
              ),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        final name = _name.text.trim();
                        if (name.isEmpty) {
                          throw const LibraryFailure(
                            'Informe um nome para o Social.',
                          );
                        }
                        await _api.request(
                          'social/preferences',
                          body: {'displayName': name, 'automatic': _automatic},
                        );
                        _message = 'Preferências salvas.';
                      }),
                child: const Text('Salvar preferências'),
              ),
              const Divider(height: 34),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        final data = await _api.request(
                          'account/export/archive',
                          bytes: true,
                          timeout: const Duration(minutes: 5),
                        ) as Uint8List;
                        await FileSaver.instance.saveFile(
                          name: 'meu-acervo-dados-da-conta',
                          bytes: data,
                          fileExtension: 'zip',
                          mimeType: MimeType.zip,
                        );
                        _message = 'Arquivo ZIP gerado.';
                      }),
                child: const Text('Exportar dados da conta'),
              ),
              TextButton(
                onPressed: _busy ? null : _deletion,
                child: const Text('Excluir conta'),
              ),
            ] else if (!_busy)
              OutlinedButton(
                onPressed: _load,
                child: const Text('Tentar novamente'),
              ),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null)
              Semantics(liveRegion: true, child: Text(_message!)),
          ],
        ),
      ),
    ),
  );
}
