import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../../core/errors/library_failure.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/presentation/controllers/book_list_controller.dart';
import '../../../guest_library/presentation/pages/book_form_page.dart';
import '../controllers/library_controller.dart';
import '../controllers/connected_book_registration.dart';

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
  final selected = (id: target.id, name: target.name);
  final details = await Navigator.push<BookEdit>(
    context,
    MaterialPageRoute(
      builder: (_) => BookFormPage(
        library: drafts,
        selected: selected,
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
  if (!context.mounted || details == null) return;
  final pendingKey = 'connected-pending:${target.id}';
  final payload = jsonEncode([
    details.destination,
    details.quantity,
    details.book.toJson(),
  ]);
  var operation = const Uuid().v4();
  try {
    final previous = await drafts.preference(pendingKey);
    if (previous != null && previous.isNotEmpty) {
      final saved = jsonDecode(previous) as Map<String, dynamic>;
      if (saved['payload'] == payload && saved['id'] is String) {
        operation = saved['id'] as String;
      }
    }
    await drafts.setPreference(
      pendingKey,
      jsonEncode({'id': operation, 'payload': payload}),
    );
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
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _ConfirmConnectedBook(api: api, details: details, operation: operation),
  );
  if (result != true) return;
  try {
    await drafts.setPreference('draft:${target.id}', '');
    await drafts.setPreference(pendingKey, '');
  } catch (_) {
    // Keep the successful registration even if draft cleanup fails.
  }
  if (context.mounted) await refresh();
}

class _ConfirmConnectedBook extends StatefulWidget {
  const _ConfirmConnectedBook({
    required this.api,
    required this.details,
    required this.operation,
  });
  final String operation;
  final AcervoApi api;
  final BookEdit details;

  @override
  State<_ConfirmConnectedBook> createState() => _ConfirmConnectedBookState();
}

class _ConfirmConnectedBookState extends State<_ConfirmConnectedBook> {
  late final _registration = ConnectedBookRegistration(
    widget.api,
    widget.details,
    widget.operation,
  );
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
          _error = _registration.registered
              ? 'Livro cadastrado. Não foi possível salvar a capa. ${error is LibraryFailure ? error.message : 'Tente novamente.'}'
              : 'Não foi possível concluir o cadastro. Tente novamente.';
        });
      }
    }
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
            onPressed: () => Navigator.pop(context, _registration.registered),
            child: Text(
              _registration.registered ? 'Concluir cadastro' : 'Fechar',
            ),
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
