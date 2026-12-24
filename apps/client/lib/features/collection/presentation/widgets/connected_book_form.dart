import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../../core/errors/library_failure.dart';
import '../../../catalog/domain/entities/category.dart';
import '../../../catalog/domain/entities/edition.dart';
import '../../../catalog/domain/isbn.dart';
import '../../../contributions/data/datasources/contributions_remote_datasource.dart';
import '../../../contributions/data/repositories/rest_contributions_repository.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/data/guest_transfer.dart';
import '../../../guest_library/presentation/controllers/book_list_controller.dart';
import '../../../guest_library/presentation/pages/book_form_page.dart';
import '../../data/repositories/rest_library_repository.dart';
import '../controllers/library_controller.dart';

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
  String get _operation => widget.operation;
  Edition? _edition;
  bool _registered = false;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _submit();
  }

  Future<Edition> _findOrCreate(GuestCopy book) async {
    final isbn = isbn13(book.isbn);
    if (isbn != null) {
      final found = await RestLibraryRepository(widget.api)
          .search(isbn, null, 0);
      final exact = found.items.where((edition) {
        return isbn13(edition.isbn ?? '') == isbn &&
            (book.editionLabel.isEmpty || book.editionLabel == edition.label) &&
            (book.publisher.isEmpty || book.publisher == edition.publisher);
      }).firstOrNull;
      if (exact != null) return exact;
    }
    return RestContributionsRepository(
      ContributionsRemoteDataSource(widget.api),
    ).submitEdition(
      workId: _operation,
      editionId: _operation,
      title: book.title,
      author: book.author,
      category: Category.book,
      isbn: book.isbn,
      label: book.editionLabel.isEmpty ? 'Edição' : book.editionLabel,
      publisher: book.publisher,
    );
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final details = widget.details;
    final book = details.book;
    try {
      final edition = _edition ??= await _findOrCreate(book);
      if (!_registered) {
        final copies = [
          for (int i = 0; i < details.quantity; i++)
            GuestCopy.fromJson({
              ...book.toJson(),
              'id': const Uuid().v5(Namespace.url.value, '$_operation/$i'),
            }),
        ];
        await GuestTransfer(widget.api).send(details.destination, copies, {
          for (final copy in copies) copy.id: edition.id,
        }, preview: false);
        _registered = true;
      }
      if (details.cover case final bytes?) {
        await widget.api.request(
          'catalog/editions/${edition.id}/cover',
          body: {'data': base64Encode(bytes)},
        );
      }
      if (mounted) {
        setState(() => _busy = false);
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _registered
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
            onPressed: () => Navigator.pop(context, _registered),
            child: Text(_registered ? 'Concluir sem capa' : 'Fechar'),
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
