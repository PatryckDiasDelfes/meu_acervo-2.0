import 'catalog_cover_request_card.dart';
import 'catalog_cover_review_dialog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';

class CatalogCoverRequests extends StatefulWidget {
  const CatalogCoverRequests({
    super.key,
    required this.api,
    required this.moderating,
    this.editionId,
  });

  final AcervoApi api;
  final bool moderating;
  final String? editionId;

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
    query: widget.editionId == null ? null : {'editionId': widget.editionId!},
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
      builder: (_) => CatalogCoverReviewDialog(
        title: row['title'] as String,
        edition: row['label'] as String?,
        publisher: row['publisher'] as String?,
        isbn: row['isbn'] as String?,
        own: row['own'] == true,
        preview: preview,
      ),
    );
    if (decision == null || !mounted) return;
    final reason = decision == 'rejected' ? await _askForReason() : null;
    if (!mounted || (decision == 'rejected' && reason == null)) return;
    await _send('catalog/cover-requests/$id/review', {
      'status': decision,
      'reason': ?reason,
    });
  }

  Future<String?> _askForReason() {
    final form = GlobalKey<FormState>();
    var reason = '';
    return showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Motivo da recusa'),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Explique o motivo para quem enviou a capa',
            ),
            onChanged: (value) => reason = value.trim(),
            validator: (_) => reason.isEmpty ? 'Informe o motivo.' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, reason);
            },
            child: const Text('Confirmar recusa'),
          ),
        ],
      ),
    );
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
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            widget.editionId == null
                ? 'Contribuições de capa'
                : 'Compartilhamento da capa',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        if (snapshot.connectionState != ConnectionState.done || _busy)
          const LinearProgressIndicator()
        else if (snapshot.hasError)
          TextButton(
            onPressed: _reload,
            child: const Text('Tentar carregar as capas'),
          )
        else if (snapshot.data?.isEmpty == true)
          if (widget.editionId == null)
            const ListTile(title: Text('Nenhuma contribuição de capa.'))
          else
            const CatalogCoverRequestCard(status: 'private'),
        for (final row in (snapshot.data ?? const []).whereType<Map>())
          CatalogCoverRequestCard(
            title: widget.editionId == null ? row['title'] as String : null,
            edition: widget.editionId == null
                ? [row['label'], row['publisher'], row['isbn']]
                      .whereType<String>()
                      .where((value) => value.trim().isNotEmpty)
                      .join(' · ')
                : null,
            status: row['status'] as String,
            reason: row['status'] == 'rejected'
                ? row['rejectionReason'] as String? ?? 'Motivo não registrado.'
                : null,
            action: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => widget.moderating
                        ? _review(row)
                        : _withdraw(row['id'] as String),
              icon: Icon(
                widget.moderating ? Icons.visibility_outlined : Icons.undo,
              ),
              label: Text(widget.moderating ? 'Revisar' : 'Retirar'),
            ),
          ),
      ],
    ),
  );
}
