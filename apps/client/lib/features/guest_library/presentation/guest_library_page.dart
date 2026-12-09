import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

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

  Future<void> _edit([GuestCopy? copy]) async {
    final details =
        await showDialog<({String title, String author, String location})>(
          context: context,
          builder: (_) => _CopyDialog(copy: copy),
        );
    if (!mounted || details == null) return;
    await _perform(
      () => widget.library.save(
        collectionId: _selected.id,
        id: copy?.id,
        title: details.title,
        author: details.author,
        location: details.location,
      ),
    );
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
    final copies = [...?_copies]
      ..sort((a, b) {
        final byLocation = a.location.toLowerCase().compareTo(
          b.location.toLowerCase(),
        );
        return byLocation == 0
            ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
            : byLocation;
      });
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Acervo'),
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
        label: const Text('Novo exemplar'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              const PageIntro(
                eyebrow: 'Biblioteca pessoal',
                title: 'Seu acervo',
                description: 'Organize seus exemplares e estantes neste dispositivo. Seus dados permanecem locais até você decidir entrar.',
                icon: LucideIcons.library,
              ),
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
              for (final copy in copies)
                Card(
                  child: ListTile(
                    title: Text(copy.title),
                    subtitle: Text(
                      [
                        copy.author,
                        copy.location,
                      ].where((value) => value.isNotEmpty).join(' · '),
                    ),
                    onTap: canEdit ? () => _edit(copy) : null,
                    trailing: IconButton(
                      tooltip: 'Remover exemplar',
                      onPressed: canEdit ? () => _remove(copy) : null,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CopyDialog extends StatefulWidget {
  const _CopyDialog({this.copy});

  final GuestCopy? copy;

  @override
  State<_CopyDialog> createState() => _CopyDialogState();
}

class _CopyDialogState extends State<_CopyDialog> {
  final _form = GlobalKey<FormState>();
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
    title: Text(widget.copy == null ? 'Novo exemplar' : 'Editar exemplar'),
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
            controller: _location,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Estante ou localização',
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
            title: _title.text,
            author: _author.text,
            location: _location.text,
          ));
        },
        child: const Text('Salvar'),
      ),
    ],
  );
}
