import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  Map<String, dynamic>? _status;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  Future<void> _load() async {
    _status =
        await widget.api.request('billing/status') as Map<String, dynamic>;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on LibraryFailure catch (failure) {
      _message = failure.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _checkout() => _run(() async {
    final result = await widget.api.request(
      'billing/checkout',
      body: const {},
    ) as Map<String, dynamic>;
    if (!await launchUrl(
      Uri.parse(result['url'] as String),
      webOnlyWindowName: '_self',
    )) {
      _message = 'O navegador não conseguiu abrir o Mercado Pago.';
    }
  });

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Cancelar renovação?'),
        content: const Text(
          'Seu acesso continua até o fim do período pago. Seus registros ficam no acervo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cancelar renovação'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _run(() async {
      await widget.api.request('billing/cancel', body: const {});
      await _load();
      _message = 'Renovação cancelada.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final state = status?['subscription'] as String?;
    final enabled = status?['checkoutEnabled'] == true;
    final price = ((status?['amountCents'] as num? ?? 0) / 100)
        .toStringAsFixed(2)
        .replaceAll('.', ',');
    final frequency = (status?['frequency'] as num?)?.toInt() ?? 0;
    final unit = status?['frequencyUnit'] == 'months'
        ? (frequency == 1 ? 'mês' : 'meses')
        : (frequency == 1 ? 'dia' : 'dias');
    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 550),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PageIntro(
                eyebrow: 'Experiência ampliada',
                title: status?['premium'] == true
                    ? 'Premium ativo'
                    : 'Meu Acervo Premium',
                description:
                    'Amplie sua experiência de leitura e organize capítulos em operações em lote.',
                icon: Icons.workspace_premium_outlined,
              ),
              const Text(
                'Marque ou desmarque intervalos de capítulos em uma operação.',
              ),
              const SizedBox(height: 12),
              if (kIsWeb && enabled) ...[
                Text(
                  r'R$ '
                  '$price a cada $frequency $unit',
                ),
                if (status?['testMode'] == true)
                  const Text('Ambiente de teste do Mercado Pago.'),
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_message case final message?)
                Semantics(liveRegion: true, child: Text(message)),
              if (state == 'pending' || state == 'creating')
                const Text('A contratação aguarda confirmação.'),
              if (kIsWeb &&
                  enabled &&
                  status?['premium'] != true &&
                  (state == null ||
                      ['pending', 'failed', 'cancelled'].contains(state)))
                FilledButton(
                  onPressed: _busy ? null : _checkout,
                  child: const Text('Continuar no Mercado Pago'),
                ),
              if (enabled &&
                  ['pending', 'authorized', 'paused'].contains(state))
                OutlinedButton(
                  onPressed: _busy ? null : _cancel,
                  child: const Text('Cancelar renovação'),
                ),
              if (kIsWeb && !enabled && status != null)
                const Text('A contratação ainda está em preparação.'),
              TextButton(
                onPressed: _busy ? null : () => _run(_load),
                child: const Text('Atualizar status'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
