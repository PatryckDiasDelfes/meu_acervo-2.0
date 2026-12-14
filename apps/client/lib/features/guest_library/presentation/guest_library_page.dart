import 'pages/collector_page.dart';
import 'controllers/collector.dart';
import 'pages/organize_page.dart';
import '../../catalog/presentation/pages/scan_page.dart';
import '../../catalog/data/book_lookup.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';

import 'controllers/book_list_controller.dart';
import 'pages/book_details_page.dart';
import 'pages/book_form_page.dart';
import 'widgets/book_cover.dart';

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
  late final c = BookListController(widget.library);
  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _perform(Future<void> Function() op) => c.run(op, _refresh);
  @override
  void initState() {
    super.initState();
    _perform(c.load);
  }

  Future<void> _details(List<GuestCopy> group) async {
    final result = await Navigator.push<CopyChoice>(
      context,
      MaterialPageRoute(builder: (_) => BookDetailsPage(widget.library, group)),
    );
    if (!mounted || result == null) return;
    switch (result.action) {
      case CopyAction.edit:
        await _edit(result.copy);
      case CopyAction.remove:
        await _remove(result.copy);
      case CopyAction.add:
        await _edit(null, result.copy);
    }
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
    await _perform(() => c.create(saved));
  }

  bool _stopBatch = false;
  Future<void> _batch() async {
    _stopBatch = false;
    final codes = await scanBooks(context, batch: true);
    if (!mounted || codes == null) return;
    for (final (i, isbn) in codes.indexed) {
      await _edit(null, null, isbn, 'Livro ${i + 1} de ${codes.length}');
      if (!mounted || c.error != null || _stopBatch) return;
    }
  }

  Future<void> _edit([
    GuestCopy? copy,
    GuestCopy? seed,
    String? isbn,
    String? position,
  ]) async {
    final local = isbn == null
        ? null
        : c.copies!.where((copy) => validIsbn(copy.isbn) == isbn).firstOrNull;
    final details = await Navigator.push<BookEdit>(
      context,
      MaterialPageRoute(
        builder: (_) => BookFormPage(
          copy: copy,
          seed: seed ?? local,
          scan: local == null ? isbn : null,
          position: position,
          library: widget.library,
          locations: c.locations,
          collections: c.collections,
          selected: c.selected,
        ),
      ),
    );
    if (!mounted) return;
    if (details == null) {
      if (position != null) {
        _stopBatch =
            await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Encerrar o lote?'),
                content: const Text('Livros já salvos serão mantidos.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Pular livro'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Encerrar'),
                  ),
                ],
              ),
            ) ??
            true;
      }
      return;
    }
    final book = details.book;
    var duplicate = false;
    if (copy == null && seed == null) {
      try {
        duplicate = await c.hasEdition(details);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível consultar o acervo de destino.'),
            ),
          );
        }
        return;
      }
    }
    if (duplicate) {
      if (!mounted) return;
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
    if (!mounted) return;
    await _perform(() => c.save(details, copy?.id));
    if (!mounted || c.error != null) return;
    if (copy == null && seed == null && isbn == null) {
      await widget.library.setPreference('draft:${c.selected.id}', '');
      if (!mounted) return;
    }
    if (copy == null && isbn == null) {
      setState(() => c.filter = '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${book.title} salvo.'),
          action: SnackBarAction(
            label: 'Adicionar outro',
            onPressed: () {
              if (mounted && !c.busy) _edit();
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
    final id = c.selected.id;
    await _perform(() => c.remove(copy));
    if (mounted && c.error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Exemplar na lixeira.'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () {
              if (mounted) {
                _perform(() async {
                  await widget.library.restore(id, copy.id);
                  await c.load();
                });
              }
            },
          ),
        ),
      );
    }
  }

  Future<void> _export() async {
    try {
      await FileSaver.instance.saveFile(
        name: 'meu-acervo-visitante',
        bytes: Uint8List.fromList(
          utf8.encode(widget.library.export(c.copies!)),
        ),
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
    final canEdit = c.canEdit;
    final groups = c.groups.values.toList(growable: false);
    final appearance = context.watch<ThemeController?>();
    return Scaffold(
      appBar: AppBar(
        title: Text(c.selected.name),
        actions: [
          if (appearance != null)
            PopupMenuButton<ThemeMode>(
              tooltip: 'Tema',
              icon: const Icon(Icons.palette_outlined),
              initialValue: appearance.mode,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: ThemeMode.system,
                  child: Text('Automático'),
                ),
                PopupMenuItem(
                  value: ThemeMode.light,
                  child: Text('Claro'),
                ),
                PopupMenuItem(
                  value: ThemeMode.dark,
                  child: Text('Escuro'),
                ),
              ],
              onSelected: (mode) async {
                try {
                  await appearance.select(mode);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Não foi possível salvar o tema.'),
                      ),
                    );
                  }
                }
              },
            ),
          PopupMenuButton<String>(
            enabled: canEdit,
            tooltip: 'Ferramentas do acervo',
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'collector',
                child: Text('Colecionador'),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Text('Exportar acervo'),
              ),
            ],
            onSelected: (v) async {
              if (v == 'export') return _export();
              final key = 'collector:${c.selected.id}';
              final lib = widget.library;
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CollectorPage(
                    Collector(c.copies!, (s) => lib.setPreference(key, s)),
                    () => lib.preference(key),
                    guest: lib,
                    collection: c.selected.id,
                  ),
                ),
              );
              if (mounted) await _perform(c.load);
            },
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
          c.copies?.isEmpty == true
              ? 'Adicionar primeiro livro'
              : 'Adicionar livro',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverList.list(
                  children: [
                    const Text('Salvo neste dispositivo'),
                    if (canEdit)
                      Wrap(
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.qr_code_scanner),
                            onPressed: _batch,
                            label: const Text('Lote'),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.shelves),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => OrganizePage(c),
                                ),
                              );
                              if (mounted) await _perform(c.load);
                            },
                            label: const Text('Organizar'),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.bar_chart),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SummaryPage(c.copies!),
                              ),
                            ),
                            label: const Text('Resumo'),
                          ),
                        ],
                      ),
                    if (widget.notice case final notice?) Text(notice),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value:
                                c.collections.any(
                                  (item) => item.id == c.selected.id,
                                )
                                ? c.selected.id
                                : null,
                            items: [
                              for (final item in c.collections)
                                DropdownMenuItem(
                                  value: item.id,
                                  child: Text(
                                    item.id == c.selected.id
                                        ? '${c.copies?.length ?? 0} exemplares · Trocar acervo'
                                        : item.name,
                                  ),
                                ),
                            ],
                            onChanged: canEdit
                                ? (id) {
                                    if (id == null || id == c.selected.id) {
                                      return;
                                    }
                                    _perform(
                                      () => c.select(
                                        c.collections.firstWhere(
                                          (item) => item.id == id,
                                        ),
                                      ),
                                    );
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
                    if (c.busy) const LinearProgressIndicator(),
                    if (c.error case final error?)
                      ListTile(
                        title: Text(error),
                        trailing: TextButton(
                          onPressed: () => _perform(c.load),
                          child: const Text('Tentar novamente'),
                        ),
                      ),
                    if (c.copies?.isEmpty ?? false)
                      const ListTile(title: Text('Seu acervo está vazio.')),
                    if (c.copies?.isNotEmpty == true) ...[
                      TextFormField(
                        key: ValueKey((c.selected.id, c.copies)),
                        initialValue: c.filter,
                        decoration: const InputDecoration(
                          labelText: 'Título, autor, ISBN ou estante',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(
                          () => c.filter = value.trim().toLowerCase(),
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          PopupMenuButton<String>(
                            tooltip: 'Filtrar por estante',
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: '*',
                                child: Text('Todas as estantes'),
                              ),
                              const PopupMenuItem(
                                value: '',
                                child: Text('Sem estante'),
                              ),
                              for (final name in c.locations)
                                PopupMenuItem(value: name, child: Text(name)),
                            ],
                            onSelected: (v) =>
                                setState(() => c.shelf = v == '*' ? null : v),
                            child: Chip(
                              label: Text(
                                c.shelf == ''
                                    ? 'Sem estante'
                                    : c.shelf ?? 'Estantes',
                              ),
                              avatar: const Icon(Icons.filter_list),
                            ),
                          ),
                          ActionChip(
                            label: Text(
                              c.descending ? 'Título Z–A' : 'Título A–Z',
                            ),
                            onPressed: () =>
                                setState(() => c.descending = !c.descending),
                          ),
                          IconButton(
                            tooltip: c.grid ? 'Lista' : 'Grade',
                            icon: Icon(c.grid ? Icons.list : Icons.grid_view),
                            onPressed: () => setState(() => c.grid = !c.grid),
                          ),
                        ],
                      ),
                      if (groups.isEmpty)
                        const ListTile(title: Text('Nenhum livro encontrado.')),
                    ],
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                sliver: c.grid
                    ? SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 230,
                              mainAxisExtent: 204,
                            ),
                        itemCount: groups.length,
                        itemBuilder: (_, i) {
                          final group = groups[i];
                          return InkWell(
                            onTap: canEdit ? () => _details(group) : null,
                            child: Column(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: BookCover(
                                      widget.library,
                                      group.first,
                                      width: 92,
                                    ),
                                  ),
                                ),
                                Text(
                                  group.first.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text('${group.length} un.'),
                              ],
                            ),
                          );
                        },
                      )
                    : SliverList.separated(
                        itemCount: groups.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final group = groups[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 6,
                            ),
                            leading: BookCover(
                              widget.library,
                              group.first,
                              width: 40,
                            ),
                            title: Text(
                              group.first.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            subtitle: Text(
                              [
                                group.first.author,
                                group.length == 1
                                    ? (group.first.location.isEmpty
                                          ? 'Sem estante'
                                          : group.first.location)
                                    : '${group.length} exemplares',
                              ].where((v) => v.isNotEmpty).join(' · '),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: canEdit ? () => _details(group) : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
