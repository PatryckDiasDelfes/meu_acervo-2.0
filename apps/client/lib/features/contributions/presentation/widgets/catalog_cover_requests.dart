import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';

class CatalogCoverRequests extends StatefulWidget {
  const CatalogCoverRequests({
    super.key,
    required this.api,
    required this.moderating,
  });

  final AcervoApi api;
  final bool moderating;

  @override
  State<CatalogCoverRequests> createState() => _CatalogCoverRequestsState();
}

class _CatalogCoverRequestsState extends State<CatalogCoverRequests> {
  late var _items = _load();
  bool _busy = false;

  Future<List<dynamic>> _load() async => await widget.api.request(
    widget.moderating
        ? 'catalog/cover-requests/moderation'
        : 'catalog/cover-requests',
  ) as List<dynamic>;

  void _reload() => setState(() => _items = _load());

  Future<void> _review(Map row) async {
    final id = row['id'];
    final preview = widget.api.request(
      'catalog/cover-requests/$id/image',
      bytes: true,
    );
    final decision = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(row['title'] as String),
        scrollable: true,
        content: FutureBuilder<Object?>(
          future: preview,
          builder: (_, snapshot) {
            final bytes = snapshot.data;
            if (bytes is Uint8List) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.memory(bytes, height: 250, fit: BoxFit.contain),
                  Text(
                    [
                      row['label'],
                      row['publisher'],
                      row['isbn'],
                    ].whereType<String>().join(' · '),
                  ),
                  const Text(
                    'Confira a edição e a autorização antes de publicar.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: row['own'] == true
                        ? null
                        : () => Navigator.pop(dialog, 'approved'),
                    child: const Text('Aprovar e publicar'),
                  ),
                ],
              );
            }
            if (snapshot.hasError) {
              return const Text('Não foi possível abrir a capa.');
            }
            return const LinearProgressIndicator();
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Fechar'),
          ),
          TextButton(
            onPressed: row['own'] == true
                ? null
                : () => Navigator.pop(dialog, 'rejected'),
            child: const Text('Recusar'),
          ),
        ],
      ),
    );
    if (decision != null && mounted) {
      await _send('catalog/cover-requests/$id/review', {'status': decision});
    }
  }

  Future<void> _withdraw(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Retirar contribuição de capa?'),
        content: const Text(
          'A contribuição sairá da fila ou do catálogo. A capa pessoal continua na sua biblioteca.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Retirar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _send('catalog/cover-requests/$id/withdraw', const {});
    }
  }

  Future<void> _send(String path, Map<String, Object?> body) async {
    setState(() => _busy = true);
    try {
      await widget.api.request(path, body: body);
      if (mounted) _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is LibraryFailure
                  ? error.message
                  : 'Não foi possível atualizar a contribuição.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: _items,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ListTile(title: Text('Contribuições de capa')),
        if (snapshot.connectionState != ConnectionState.done || _busy)
          const LinearProgressIndicator()
        else if (snapshot.hasError)
          TextButton(
            onPressed: _reload,
            child: const Text('Tentar carregar as capas'),
          )
        else if (snapshot.data?.isEmpty == true)
          const ListTile(title: Text('Nenhuma contribuição de capa.')),
        for (final row in (snapshot.data ?? const []).whereType<Map>())
          ListTile(
            title: Text(row['title'] as String),
            subtitle: Text(switch (row['status']) {
              'approved' => 'Publicada',
              'rejected' => 'Recusada',
              _ => 'Em revisão',
            }),
            trailing: TextButton(
              onPressed: _busy
                  ? null
                  : () => widget.moderating
                        ? _review(row)
                        : _withdraw(row['id'] as String),
              child: Text(widget.moderating ? 'Revisar' : 'Retirar'),
            ),
          ),
      ],
    ),
  );
}
