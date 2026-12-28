import 'package:material_ui/material_ui.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../../core/errors/library_failure.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/presentation/controllers/book_list_controller.dart';
import '../../../guest_library/presentation/pages/book_form_page.dart';
import '../controllers/library_controller.dart';
import '../controllers/connected_book_registration.dart';
import '../controllers/connected_registration_draft.dart';

Future<void> openConnectedBookForm({
  required BuildContext context,
  required AcervoApi api,
  required LibraryController library,
  required Iterable<String> locations,
  required Future<void> Function() refresh,
}) async {
  final target = library.selected;
  if (target == null) return;
  final drafts = GuestLibrary.accountDrafts(library.accountId);
  ConnectedRegistrationDraft? draft;
  try {
    draft = await ConnectedRegistrationDraft.load(drafts);
    if (!context.mounted) return;
    if (draft == null) {
      final details = await _openForm(
        context,
        api,
        library,
        drafts,
        target.id,
        target.name,
        locations,
      );
      if (!context.mounted || details == null) return;
      draft = await ConnectedRegistrationDraft.prepare(
        drafts,
        target.id,
        details,
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível preparar o cadastro. Tente novamente.',
          ),
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;

  final registration = draft.registration(api, drafts);
  final completed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ConfirmConnectedBook(registration: registration),
  );
  if (completed == true) {
    try {
      await draft.clear(drafts);
    } catch (_) {
      // A retry uses the same saved operation if cleanup fails.
    }
  }
  if (context.mounted && registration.registered) {
    await refresh();
    if (context.mounted && completed != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cadastro pendente. Abra Adicionar livro para retomar.',
          ),
        ),
      );
    }
  }
}

Future<BookEdit?> _openForm(
  BuildContext context,
  AcervoApi api,
  LibraryController library,
  GuestLibrary drafts,
  String id,
  String name,
  Iterable<String> locations,
) => Navigator.push<BookEdit>(
  context,
  MaterialPageRoute(
    builder: (_) => BookFormPage(
      library: drafts,
      selected: (id: id, name: name),
      locations: locations.toList(),
      shelvesFor: (id) async {
        final rows =
            await api.request('collection/acervos/$id/shelves') as List;
        return [for (final row in rows) row['name'] as String];
      },
      collections: [
        for (final item in library.acervos) (id: item.id, name: item.name),
      ],
    ),
  ),
);

class _ConfirmConnectedBook extends StatefulWidget {
  const _ConfirmConnectedBook({required this.registration});
  final ConnectedBookRegistration registration;

  @override
  State<_ConfirmConnectedBook> createState() => _ConfirmConnectedBookState();
}

class _ConfirmConnectedBookState extends State<_ConfirmConnectedBook> {
  ConnectedBookRegistration get _registration => widget.registration;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _submit();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pendingCovers = await _registration.submit();
      if (!mounted) return;
      if (pendingCovers > 0) {
        setState(() {
          _busy = false;
          _error =
              'Cadastro confirmado. Faltou salvar a capa de '
              '$pendingCovers exemplar(es). Tente novamente para concluir.';
        });
        return;
      }
      setState(() => _busy = false);
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          final detail =
              error is LibraryFailure && error.message.trim().isNotEmpty
              ? error.message.trim()
              : 'Tente novamente.';
          _error = _registration.registered
              ? 'Livro cadastrado. Não foi possível salvar a capa. $detail'
              : 'Não foi possível concluir o cadastro. $detail';
        });
      }
    }
  }

  Future<void> _discard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Descartar cadastro pendente?'),
        content: const Text(
          'Os exemplares já confirmados ficarão no acervo. As capas pendentes serão descartadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Salvar no acervo'),
      content: _busy ? const LinearProgressIndicator() : Text(_error ?? ''),
      actions: [
        if (!_busy) ...[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar depois'),
          ),
          TextButton(
            onPressed: _discard,
            child: const Text('Descartar pendência'),
          ),
          FilledButton(
            onPressed: _submit,
            child: const Text('Tentar novamente'),
          ),
        ],
      ],
    ),
  );
}
