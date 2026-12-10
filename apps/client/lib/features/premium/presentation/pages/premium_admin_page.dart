import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';

class PremiumAdminPage extends StatefulWidget {
  const PremiumAdminPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<PremiumAdminPage> createState() => _PremiumAdminPageState();
}

class _PremiumAdminPageState extends State<PremiumAdminPage> {
  final _form = GlobalKey<FormState>();
  final _account = TextEditingController();
  final _days = TextEditingController(text: '30');
  Map<String, dynamic>? _dashboard;
  Map<String, dynamic>? _details;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run({int? days, bool consult = false}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final code = _account.text.trim().toLowerCase();
    try {
      if (days != null) {
        await widget.api.request(
          'billing/admin/grants/$code',
          body: {'days': days},
        );
      }
      if (consult || days != null) {
        _details = null;
        _details = await widget.api.request(
          'billing/admin/accounts/$code',
        ) as Map<String, dynamic>;
      }
      if (!consult) {
        _dashboard =
            await widget.api.request('billing/admin') as Map<String, dynamic>;
      }
      if (days != null) {
        _message = days == 0
            ? 'Acesso manual revogado.'
            : 'Acesso manual concedido.';
      }
    } on LibraryFailure catch (error) {
      _message = error.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change({required bool revoke}) async {
    if (!_form.currentState!.validate()) return;
    final duration = int.tryParse(_days.text);
    if (!revoke && (duration == null || duration < 1 || duration > 365)) {
      setState(() => _message = 'Informe de 1 a 365 dias.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          revoke ? 'Revogar o acesso manual?' : 'Conceder acesso manual?',
        ),
        content: Text(
          revoke
              ? 'A assinatura paga e o período adquirido continuam válidos.'
              : 'A conta receberá Premium por ${_days.text} dias, sem cobrança. Uma concessão anterior será substituída.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(days: revoke ? 0 : duration!);
    }
  }

  @override
  void dispose() {
    _account.dispose();
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    final details = _details;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administração Premium'),
        actions: [
          IconButton(
            onPressed: _busy ? null : () => _run(),
            tooltip: 'Atualizar painel',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Gestão da plataforma',
                title: 'Administração Premium',
                description:
                    'Consulte assinaturas e gerencie concessões manuais de acesso.',
                icon: Icons.admin_panel_settings_outlined,
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_message != null)
                Semantics(liveRegion: true, child: Text(_message!)),
              if (dashboard != null) ...[
                ListTile(
                  title: Text(
                    'R\$ ${((dashboard['amountCents'] as num) / 100).toStringAsFixed(2).replaceAll('.', ',')}',
                  ),
                  subtitle: Text(
                    'Mercado Pago: ${switch (dashboard['mode']) {
                      'live' => 'produção',
                      'test' => 'teste',
                      _ => 'desativado',
                    }} · ${dashboard['activeGrants']} concessões ativas',
                  ),
                ),
                for (final subscription in dashboard['subscriptions'] as List)
                  ListTile(
                    title: Text(switch (subscription['status']) {
                      'authorized' => 'Autorizadas',
                      'cancelled' => 'Canceladas',
                      'paused' => 'Pausadas',
                      'failed' => 'Falhas',
                      'creating' => 'Em criação',
                      _ => 'Pendentes',
                    }),
                    subtitle: Text(
                      subscription['testMode'] == true ? 'Teste' : 'Produção',
                    ),
                    trailing: Text('${subscription['total']}'),
                  ),
                const Divider(),
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _account,
                        textInputAction: TextInputAction.search,
                        onFieldSubmitted: (_) => _consult(),
                        onChanged: (_) => setState(() {
                          _details = null;
                          _message = null;
                        }),
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Código da conta',
                        ),
                        validator: (value) =>
                            RegExp(
                              r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
                            ).hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Informe um código de conta válido.',
                      ),
                      OutlinedButton(
                        onPressed: _busy ? null : _consult,
                        child: const Text('Consultar conta'),
                      ),
                      if (details != null) ...[
                        _accountDetails(context, details),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _days,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Dias de acesso',
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _busy
                                  ? null
                                  : () => _change(revoke: false),
                              child: const Text('Conceder acesso'),
                            ),
                            TextButton(
                              onPressed: _busy || details['manualUntil'] == null
                                  ? null
                                  : () => _change(revoke: true),
                              child: const Text('Revogar acesso'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Text(
                  'Histórico de gestão',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if ((dashboard['events'] as List).isEmpty)
                  const Text('Nenhuma alteração registrada.'),
                for (final event in dashboard['events'] as List)
                  ListTile(
                    title: Text(
                      event['validUntil'] == null
                          ? 'Acesso revogado'
                          : 'Acesso concedido até ${_date(context, event['validUntil'] as String)}',
                    ),
                    subtitle: Text(
                      'Conta ${event['accountId']}\nAdministrador ${event['actorId']} · ${_date(context, event['changedAt'] as String)}',
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _consult() {
    if (!_busy && _form.currentState!.validate()) {
      _run(consult: true);
    }
  }

  Widget _accountDetails(BuildContext context, Map<String, dynamic> details) {
    final subscriptions = details['subscriptions'] as List<dynamic>;
    final manual = details['manualUntil'] as String?;
    final subscriptionsActive = subscriptions.any(
      (item) => item['active'] == true,
    );
    final active =
        details['legacy'] == true ||
        details['manualActive'] == true ||
        subscriptionsActive;
    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text(
              active ? 'Acesso Premium ativo' : 'Sem acesso Premium ativo',
            ),
            subtitle: Text("Conta ${details['accountId']}"),
          ),
          ListTile(
            title: const Text('Concessão manual'),
            subtitle: Text(
              manual == null
                  ? 'Sem concessão'
                  : details['manualActive'] == true
                  ? 'Válida até ${_date(context, manual)}'
                  : 'Expirou em ${_date(context, manual)}',
            ),
          ),
          if (details['legacy'] == true)
            const ListTile(
              title: Text('Acesso por configuração da conta'),
              subtitle: Text('Sem data de expiração cadastrada'),
            ),
          if (subscriptions.isEmpty)
            const ListTile(title: Text('Sem assinatura registrada')),
          for (final item in subscriptions)
            ListTile(
              title: Text(
                item['testMode'] == true
                    ? 'Mercado Pago · teste'
                    : 'Mercado Pago · produção',
              ),
              subtitle: Text(
                [
                  switch (item['status']) {
                    'authorized' => 'Assinatura autorizada',
                    'cancelled' => 'Renovação cancelada',
                    'paused' => 'Renovação pausada',
                    'failed' => 'Falha na assinatura',
                    'creating' => 'Assinatura em criação',
                    _ => 'Assinatura pendente',
                  },
                  if (item['validUntil'] case final String until)
                    'Período pago até ${_date(context, until)}'
                  else
                    'Sem período pago confirmado',
                  if (item['active'] != true) 'Sem acesso ativo neste ambiente',
                ].join(' · '),
              ),
            ),
        ],
      ),
    );
  }

  String _date(BuildContext context, String value) =>
      MaterialLocalizations.of(context)
          .formatMediumDate(DateTime.parse(value).toLocal());
}
