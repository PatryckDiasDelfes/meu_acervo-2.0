import 'dart:async';

import '../widgets/collection_views.dart';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../catalog/presentation/pages/scan_page.dart';
import '../../data/guest_library.dart';
import '../../data/inventory.dart';
import '../../data/sheet.dart';
import '../../application/controllers/collector_controller.dart';
import '../../application/guest_library_import_coordinator.dart';

class CollectorPage extends StatefulWidget {
  const CollectorPage(
    this.c,
    this.read, {
    this.guest,
    this.collection = '',
    super.key,
  });
  final CollectorController c;
  final Future<String?> Function() read;
  final GuestLibrary? guest;
  final String collection;
  @override
  State<CollectorPage> createState() => _CollectorPageState();
}

class _CollectorPageState extends State<CollectorPage> {
  CollectorController get c => widget.c;
  final query = TextEditingController();
  final _imports = GuestLibraryImportCoordinator();
  String mode = 'Todos';
  bool busy = false;
  bool parsing = false;
  bool cancelled = false;
  List<GuestCopy> visible = [];
  Timer? _typing;
  int total = 0, paid = 0;
  Widget? _review;

  @override
  void initState() {
    super.initState();
    run(() async {
      c.load(await widget.read());
      if (mounted) query.text = c.filter;
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    query.dispose();
    super.dispose();
  }

  void refresh() {
    _typing?.cancel();
    if (!mounted) return;
    final rows = c.matches(query.text, mode);
    int value = 0, cost = 0;
    for (final b in rows) {
      value += b.inventory.value;
      cost += b.inventory.paid;
    }
    setState(() {
      visible = rows;
      total = value;
      paid = cost;
      _review = mode == 'Aquisições' ? AcquisitionReview(rows) : null;
    });
  }

  void notify(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(Future<void> Function() op) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await op();
    } catch (_) {
      notify('Confira os dados e tente novamente.');
    } finally {
      if (mounted) {
        busy = false;
        parsing = false;
        refresh();
      }
    }
  }

  Future<String?> edit(String title, [String value = '']) async {
    var text = value;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: value,
          maxLength: 120,
          autofocus: true,
          onChanged: (v) => text = v.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  Future<void> scan() async {
    final codes = await scanBooks(context);
    if (!mounted || codes == null || codes.isEmpty) return;
    final code = barcode(codes.first);
    final items = c.index[code] ?? [];
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                items.isEmpty
                    ? 'ISBN ausente neste acervo'
                    : '${items.length} exemplar(es) encontrado(s)',
              ),
              subtitle: Text(code),
            ),
            if (items.isEmpty)
              ListTile(
                leading: const Icon(Icons.bookmark_add_outlined),
                title: const Text('Adicionar aos desejos'),
                onTap: () => Navigator.pop(ctx, 'wish'),
              ),
            for (final b in items)
              ListTile(
                title: Text(b.title),
                subtitle: Text(
                  '${b.location} • ${c.position(b)}\nPago ${reais(b.inventory.paid)}',
                ),
                trailing: Icon(
                  c.checked(b)
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                onTap: () => Navigator.pop(ctx, b.id),
              ),
          ],
        ),
      ),
    );
    if (selected == 'wish') {
      await c.update({
        'wishes': {...c.wishes, code}.toList(),
      });
    } else if (selected != null) {
      await c.update({'seen:$selected': true});
      notify('Exemplar conferido.');
    }
  }

  Future<void> importData() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Planilha ou backup',
          extensions: ['csv', 'xlsx', 'json'],
        ),
      ],
    );
    if (file == null) return;
    if (await file.length() > importLimit(file.name)) throw invalidSheet;
    if (!mounted) return;
    cancelled = false;
    setState(() => parsing = true);
    final importPreview = await _imports
        .preview(
          filename: file.name,
          bytes: await file.readAsBytes(),
          collector: c,
        )
        .whenComplete(() {
          if (mounted) setState(() => parsing = false);
        });
    final preview = importPreview.file;
    final rows = preview.books;
    if (!mounted || cancelled || rows.isEmpty) return;
    final duplicates = importPreview.duplicateIsbns;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Importar ${rows.length} exemplares?'),
        content: Text(
          '${preview.rejected > 0 ? "Backup danificado. ${preview.rejected} exemplares ficaram fora da recuperação. Apenas os blocos verificados serão importados.\n\n" : ""}'
          'Primeira linha: ${rows.first.title}\n$duplicates com ISBN já presente. Planilhas adicionam novas cópias. O JSON preserva os identificadores.\n\nUse Título, Autor, ISBN e Estante.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              preview.rejected > 0 ? 'Recuperar parte válida' : 'Importar',
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final n = await _imports.import(
      library: widget.guest!,
      collectionId: widget.collection,
      books: rows,
    );
    notify('$n exemplares adicionados.');
    if (mounted) Navigator.pop(context);
  }

  Future<void> trash() async {
    final list = await widget.guest!.trash(widget.collection);
    if (!mounted) return;
    if (list.isEmpty) {
      notify('A lixeira está vazia.');
      return;
    }
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(list[i].title),
            trailing: TextButton(
              onPressed: () => Navigator.pop(ctx, list[i].id),
              child: const Text('Restaurar'),
            ),
          ),
        ),
      ),
    );
    if (id != null) {
      await widget.guest!.restore(widget.collection, id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wishes = c.wishes;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Colecionador'),
        actions: [
          PopupMenuButton<String>(
            enabled: !busy,
            onSelected: (v) => run(() async {
              if (v == 'backup') {
                final old = await widget.guest!.backup(widget.collection);
                if (!context.mounted) return;
                if (old.isEmpty) {
                  notify('Sem exemplares anteriores à importação.');
                  return;
                }
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Recuperar livros ausentes?'),
                    content: Text(
                      'Conferir ${old.length} exemplares do backup anterior à importação. Livros existentes e itens da lixeira serão preservados.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Recuperar'),
                      ),
                    ],
                  ),
                );
                if (ok != true) return;
                final n = await widget.guest!.importBooks(
                  widget.collection,
                  old,
                );
                notify('$n exemplares recuperados.');
                if (context.mounted) Navigator.pop(context);
              }
              if (v == 'trash') return trash();
              if (v == 'import') return importData();
              if (v == 'reset') {
                await c.update({
                  for (final b in c.books) 'seen:${b.id}': false,
                });
              }
              if (v == 'wish') {
                final title = await edit('Título ou ISBN desejado');
                if (title != null && title.isNotEmpty) {
                  await c.update({
                    'wishes': {...wishes, title}.toList(),
                  });
                }
              }
            }),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'wish', child: Text('Novo desejo')),
              const PopupMenuItem(
                value: 'reset',
                child: Text('Reiniciar conferência'),
              ),
              if (widget.guest != null) ...[
                const PopupMenuItem(
                  value: 'import',
                  child: Text('Importar CSV, XLSX ou JSON'),
                ),
                const PopupMenuItem(
                  value: 'backup',
                  child: Text('Recuperar backup local'),
                ),
                const PopupMenuItem(value: 'trash', child: Text('Lixeira')),
              ],
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (parsing && !cancelled)
              TextButton(
                onPressed: () => setState(() => cancelled = true),
                child: const Text('Cancelar importação'),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: query,
                onChanged: (value) {
                  _typing?.cancel();
                  if (c.books.length < 1000 || value.isEmpty) {
                    refresh();
                  } else {
                    _typing = Timer(const Duration(milliseconds: 150), refresh);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Título, etiqueta ou estante',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Salvar filtro',
                    onPressed: () => run(() async {
                      await c.update({'filter': query.text});
                      notify('Filtro salvo.');
                    }),
                    icon: const Icon(Icons.bookmark_border),
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final m in [
                    'Todos',
                    'Estante',
                    'Aquisições',
                    'Minha ordem',
                    'Incompletos',
                    'Duplicados',
                    'Especiais',
                    'Pendentes',
                    'Linha do tempo',
                    'Este ano',
                    'Desejos',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(m),
                        selected: mode == m,
                        onSelected: (_) {
                          mode = m;
                          refresh();
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (mode != 'Desejos')
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  '${visible.length} exemplares • Pago ${reais(paid)}\nAvaliação informada ${reais(total)}',
                  textAlign: TextAlign.center,
                ),
              ),
            Expanded(
              child: mode == 'Desejos' && wishes.isEmpty
                  ? const Center(
                      child: Text('Use o menu para adicionar um desejo.'),
                    )
                  : mode != 'Desejos' && visible.isEmpty
                  ? const Center(child: Text('Nenhum exemplar neste filtro.'))
                  : mode == 'Estante'
                  ? VirtualShelf(visible, c)
                  : mode == 'Aquisições'
                  ? _review ?? const SizedBox.shrink()
                  : mode == 'Minha ordem'
                  ? ReorderableListView.builder(
                      itemCount: visible.length,
                      onReorderItem: (old, next) {
                        if (busy) return;
                        if (query.text.isNotEmpty) {
                          notify(
                            'Limpe a pesquisa para ordenar todo o acervo.',
                          );
                          return;
                        }
                        final order = visible.map((e) => e.id).toList();
                        order.insert(next, order.removeAt(old));
                        run(() => c.update({'order': order}));
                      },
                      itemBuilder: (_, i) => ListTile(
                        key: ValueKey(visible[i].id),
                        leading: Text('${i + 1}'),
                        title: Text(visible[i].title),
                        subtitle: Text(visible[i].location),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: const Icon(Icons.drag_handle),
                        ),
                      ),
                    )
                  : mode == 'Desejos'
                  ? ListView.builder(
                      itemCount: wishes.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(wishes[i]),
                        subtitle: Text(
                          c.index.containsKey(barcode(wishes[i]))
                              ? 'Já cadastrado'
                              : 'Na lista de desejos',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => run(
                            () => c.update({'wishes': wishes..removeAt(i)}),
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final b = visible[i];
                        return ListTile(
                          leading: Checkbox(
                            value: c.checked(b),
                            onChanged: (v) =>
                                run(() => c.update({'seen:${b.id}': v})),
                          ),
                          title: Text(b.title),
                          subtitle: Text(
                            [
                              b.author,
                              b.location,
                              c.position(b),
                              c.tag(b),
                              b.inventory.date,
                            ].where((e) => e.isNotEmpty).join(' • '),
                          ),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: () => run(() async {
                            final tag = await edit(
                              'Etiquetas e coleção virtual',
                              c.tag(b),
                            );
                            if (!mounted || tag == null) return;
                            final pos = await edit(
                              'Prateleira e posição',
                              c.position(b),
                            );
                            if (pos != null) {
                              await c.update({
                                'tag:${b.id}': tag,
                                'position:${b.id}': pos,
                              });
                            }
                          }),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: FilledButton.icon(
                onPressed: busy ? null : () => run(scan),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Modo livraria • Conferir ISBN'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
