import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';

class GuestLibraryPage extends StatefulWidget {
  const GuestLibraryPage({
    super.key,
    required this.library,
    this.onSignIn,
    this.exitLabel = 'Entrar',
    this.notice,
  });

  final GuestLibrary library;
  final VoidCallback? onSignIn;
  final String exitLabel;
  final String? notice;

  @override
  State<GuestLibraryPage> createState() => _GuestLibraryPageState();
}

class _GuestLibraryPageState extends State<GuestLibraryPage> {
  List<GuestCopy>? _copies;
  List<GuestCollection> _collections = [];
  GuestCollection _selected = defaultGuestCollection;

  Future<List<GuestCopy>> _load() async {
    final collections = await widget.library.collections();
    final copies = await widget.library.load(collectionId: _selected.id);
    if (mounted) setState(() => _collections = collections);
    return copies;
  }

  Future<void> _createCollection() async {
    var name = '';
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Novo acervo local'),
        content: TextField(
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Nome'),
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (name.trim().isNotEmpty) Navigator.pop(context, name.trim());
            },
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (!mounted || saved == null) return;
    await _perform(() async {
      final created = await widget.library.createCollection(saved);
      if (mounted) {
        setState(() {
          _filter = '';
          _selected = created;
          _copies = null;
        });
      }
      return _load();
    });
  }

  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _perform(_load);
  }

  Future<void> _perform(Future<List<GuestCopy>> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final copies = await operation();
      if (mounted) setState(() => _copies = copies);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível acessar o acervo local.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _filter = '';

  Future<void> _edit([GuestCopy? copy]) async {
    final details = await showDialog<_Details>(
      context: context,
      builder: (_) => _CopyDialog(
        copy: copy,
        locations:
            _copies!
                .map((item) => item.location)
                .where((name) => name.isNotEmpty)
                .toSet()
                .toList()
              ..sort(),
        collections: _collections,
        selected: _selected,
      ),
    );
    if (!mounted || details == null) return;
    final book = details.book;
    if (copy == null &&
        _copies!.any((item) => item.editionKey == book.editionKey)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Livro já cadastrado'),
          content: Text('Adicionar mais exemplares de “${book.title}”?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Adicionar exemplar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await _perform(
      () => widget.library.save(
        collectionId: _selected.id,
        destination: details.destination,
        id: copy?.id,
        quantity: details.quantity,
        title: book.title,
        author: book.author,
        isbn: book.isbn,
        location: book.location,
        condition: book.condition,
      ),
    );
    if (!mounted || _error != null) return;
    if (copy == null) {
      setState(() => _filter = '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${book.title} salvo.'),
          action: SnackBarAction(
            label: 'Adicionar outro',
            onPressed: () {
              if (mounted && !_busy) _edit();
            },
          ),
        ),
      );
    }
  }

  Future<void> _remove(GuestCopy copy) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover exemplar?'),
        content: Text(copy.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _perform(
      () => widget.library.remove(copy.id, collectionId: _selected.id),
    );
  }

  Future<void> _export() async {
    try {
      await FileSaver.instance.saveFile(
        name: 'meu-acervo-visitante',
        bytes: Uint8List.fromList(utf8.encode(widget.library.export(_copies!))),
        fileExtension: 'json',
        mimeType: MimeType.json,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Acervo exportado em JSON.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível exportar o acervo.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = !_busy && _copies != null;
    final groups = <String, List<GuestCopy>>{};
    for (final copy in [
      ...?_copies,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()))) {
      if ([
        copy.title,
        copy.author,
        copy.location,
        copy.isbn,
        copy.editionKey,
      ].any((field) => field.toLowerCase().contains(_filter))) {
        (groups[copy.editionKey] ??= []).add(copy);
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Livros'),
        actions: [
          IconButton(
            tooltip: 'Exportar acervo',
            onPressed: canEdit ? _export : null,
            icon: const Icon(Icons.download_outlined),
          ),
          if (widget.onSignIn != null)
            TextButton(
              onPressed: widget.onSignIn,
              child: Text(widget.exitLabel),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: canEdit ? _edit : null,
        icon: const Icon(Icons.add),
        label: Text(
          _copies?.isEmpty == true
              ? 'Adicionar primeiro livro'
              : 'Adicionar livro',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              const Text('Salvo neste dispositivo'),
              if (widget.notice case final notice?) Text(notice),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _collections.any((item) => item.id == _selected.id)
                          ? _selected.id
                          : null,
                      items: [
                        for (final item in _collections)
                          DropdownMenuItem(
                            value: item.id,
                            child: Text(item.name),
                          ),
                      ],
                      onChanged: canEdit
                          ? (id) {
                              if (id == null || id == _selected.id) return;
                              setState(() {
                                _filter = '';
                                _selected = _collections.firstWhere(
                                  (item) => item.id == id,
                                );
                                _copies = null;
                              });
                              _perform(_load);
                            }
                          : null,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Novo acervo local',
                    onPressed: canEdit ? _createCollection : null,
                    icon: const Icon(Icons.create_new_folder_outlined),
                  ),
                ],
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_error case final error?)
                ListTile(
                  title: Text(error),
                  trailing: TextButton(
                    onPressed: () => _perform(_load),
                    child: const Text('Tentar novamente'),
                  ),
                ),
              if (_copies?.isEmpty ?? false)
                const ListTile(title: Text('Seu acervo está vazio.')),
              if (_copies?.isNotEmpty == true) ...[
                TextFormField(
                  key: ValueKey((_selected.id, _copies)),
                  initialValue: _filter,
                  decoration: const InputDecoration(
                    labelText: 'Título, autor, ISBN ou estante',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _filter = value.trim().toLowerCase()),
                ),
                if (groups.isEmpty)
                  const ListTile(title: Text('Nenhum livro encontrado.')),
              ],
              for (final group in groups.values)
                Card(
                  child: ExpansionTile(
                    key: ValueKey((_selected.id, group.first.editionKey)),
                    title: Text(group.first.title),
                    subtitle: Text(
                      [
                        group.first.author,
                        group.first.isbn,
                        group.length == 1
                            ? '1 exemplar'
                            : '${group.length} exemplares',
                      ].where((s) => s.isNotEmpty).join(' · '),
                    ),
                    children: [
                      for (final (i, copy) in group.indexed)
                        ListTile(
                          key: ValueKey(copy.id),
                          title: Text('Exemplar ${i + 1}'),
                          subtitle: Text(
                            [
                              copy.location.isEmpty
                                  ? 'Sem estante'
                                  : copy.location,
                              copy.condition,
                            ].where((s) => s.isNotEmpty).join(' · '),
                          ),
                          onTap: canEdit ? () => _edit(copy) : null,
                          trailing: IconButton(
                            tooltip: 'Remover exemplar',
                            onPressed: canEdit ? () => _remove(copy) : null,
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Details = ({GuestCopy book, int quantity, String destination});

class _CopyDialog extends StatefulWidget {
  const _CopyDialog({
    this.copy,
    required this.selected,
    required this.locations,
    required this.collections,
  });
  final GuestCollection selected;
  final List<String> locations;
  final List<GuestCollection> collections;

  final GuestCopy? copy;

  @override
  State<_CopyDialog> createState() => _CopyDialogState();
}

class _CopyDialogState extends State<_CopyDialog> {
  final _form = GlobalKey<FormState>();
  late String _destination = widget.selected.id;
  late String _isbn = widget.copy?.isbn ?? '';
  late String _condition = widget.copy?.condition ?? '';
  int _quantity = 1;
  late final _title = TextEditingController(text: widget.copy?.title);
  late final _author = TextEditingController(text: widget.copy?.author);
  late final _location = TextEditingController(text: widget.copy?.location);

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.copy == null ? 'Adicionar livro' : 'Editar exemplar'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Título'),
            maxLength: 200,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Informe o título.'
                : null,
          ),
          TextFormField(
            controller: _author,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Autor'),
          ),
          TextFormField(
            initialValue: _isbn,
            decoration: const InputDecoration(labelText: 'ISBN (opcional)'),
            onChanged: (v) => _isbn = v.trim(),
            validator: (v) => _isbn.isNotEmpty && isbnCandidate(_isbn) == null
                ? 'Confira o ISBN.'
                : null,
          ),
          if (widget.copy == null)
            TextFormField(
              initialValue: '1',
              decoration: const InputDecoration(labelText: 'Quantidade'),
              keyboardType: TextInputType.number,
              onChanged: (v) => _quantity = int.tryParse(v) ?? 0,
              validator: (_) => _quantity < 1 || _quantity > 1000
                  ? 'Use de 1 a 1.000.'
                  : null,
            )
          else if (widget.collections.length > 1)
            DropdownButtonFormField<String>(
              initialValue: _destination,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Acervo'),
              items: [
                for (final item in widget.collections)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: (v) {
                if (v != null && v != _destination) {
                  setState(() => _destination = v);
                  _location.clear();
                }
              },
            ),
          TextFormField(
            initialValue: _condition,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Estado de conservação',
            ),
            onChanged: (v) => _condition = v,
          ),
          TextFormField(
            controller: _location,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: 'Estante ou localização',
              suffixIcon:
                  _destination == widget.selected.id &&
                      widget.locations.isNotEmpty
                  ? PopupMenuButton<String>(
                      tooltip: 'Usar estante existente',
                      onSelected: (value) => _location.text = value,
                      itemBuilder: (_) => [
                        for (final name in widget.locations)
                          PopupMenuItem(value: name, child: Text(name)),
                      ],
                    )
                  : null,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, (
            destination: _destination,
            quantity: _quantity,
            book: GuestCopy(
              id: widget.copy?.id ?? '',
              isbn: _isbn,
              condition: _condition,
              title: _title.text.trim(),
              author: _author.text.trim(),
              location: _location.text,
            ),
          ));
        },
        child: const Text('Salvar'),
      ),
    ],
  );
}
