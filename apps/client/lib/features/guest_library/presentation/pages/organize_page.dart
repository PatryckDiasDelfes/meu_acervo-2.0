import 'package:material_ui/material_ui.dart';

import '../../data/guest_library.dart';
import '../../data/inventory.dart';
import '../controllers/inventory_controller.dart';
import '../../../collection/presentation/controllers/organizer.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';

class SummaryPage extends StatelessWidget {
  const SummaryPage(this.copies, {super.key});
  final List<GuestCopy> copies;
  @override
  Widget build(BuildContext context) {
    final report = InventoryReport(copies);
    return Scaffold(
      appBar: AppBar(title: const Text('Resumo do acervo')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            '${copies.length} exemplares',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          ListTile(
            title: const Text('Investimento registrado'),
            subtitle: Text(reais(report.paid)),
          ),
          ListTile(
            title: Text('Avaliação de ${report.valued} exemplares'),
            subtitle: Text(reais(report.value)),
          ),
          const Divider(),
          Text(
            'Volumes faltantes',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Sem total informado, são considerados os volumes até o maior cadastrado.',
          ),
          if (report.missing.isEmpty)
            const Text('Informe série e volume ao editar um exemplar.'),
          for (final entry in report.missing.entries)
            ListTile(title: Text(entry.key), subtitle: Text(entry.value)),
        ],
      ),
    );
  }
}

class OrganizePage extends StatefulWidget {
  const OrganizePage(this.controller, {super.key});
  final Organizer controller;
  @override
  State<OrganizePage> createState() => _OrganizePageState();
}

class _OrganizePageState extends State<OrganizePage> {
  Organizer get c => widget.controller;
  final selected = <String>{};
  late String target = c.selected.id;
  String shelf = '';
  String filter = '';
  bool busy = false;
  late List<String> names = c.locations;
  List<GuestCopy>? _matches;
  String? _query;
  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
      _matches = null;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is LibraryFailure
                  ? error.message
                  : 'Confira o destino e o nome da estante.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editShelf(String? old) async {
    var name = old ?? '';
    final saved = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(old == null ? 'Criar estante' : 'Renomear estante'),
        content: TextFormField(
          initialValue: name,
          maxLength: 120,
          onChanged: (v) => name = v.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, name),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (!mounted || saved == null) return;
    await run(() async {
      await c.customize(target, old, saved);
      names = await c.shelves(target);
      shelf = saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_matches == null || filter != _query) {
      _query = filter;
      _matches = filter.isEmpty
          ? c.copies!
          : c.copies!
                .where(
                  (copy) => '${copy.title} ${copy.author} ${copy.location}'
                      .toLowerCase()
                      .contains(filter),
                )
                .toList();
    }
    final items = _matches!;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Organizar exemplares')),
        body: AbsorbPointer(
          absorbing: busy,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: target,
                      decoration: const InputDecoration(
                        labelText: 'Acervo de destino',
                      ),
                      items: [
                        for (final item in c.collections)
                          DropdownMenuItem(
                            value: item.id,
                            child: Text(item.name),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          run(() async {
                            names = await c.shelves(v);
                            target = v;
                            shelf = '';
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey((target, shelf)),
                      isExpanded: true,
                      initialValue: shelf,
                      decoration: const InputDecoration(
                        labelText: 'Estante de destino',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Sem estante'),
                        ),
                        for (final name in names)
                          DropdownMenuItem(value: name, child: Text(name)),
                      ],
                      onChanged: (v) => setState(() => shelf = v ?? ''),
                    ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => editShelf(null),
                          child: const Text('+ Criar estante'),
                        ),
                        if (c.canRename && shelf != '')
                          TextButton(
                            onPressed: () => editShelf(shelf),
                            child: const Text('Renomear'),
                          ),
                      ],
                    ),
                    if (c.limit != null)
                      Text('Até ${c.limit} exemplares por operação.'),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Buscar na origem',
                      ),
                      onChanged: (s) =>
                          setState(() => filter = s.toLowerCase()),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        if (selected.isEmpty) {
                          selected.addAll(
                            items
                                .take(c.limit ?? items.length)
                                .map((e) => e.id),
                          );
                        } else {
                          selected.clear();
                        }
                      }),
                      child: Text(
                        selected.isEmpty
                            ? 'Selecionar resultados'
                            : 'Limpar seleção',
                      ),
                    ),
                  ],
                );
              }
              final copy = items[index - 1];
              return CheckboxListTile(
                title: Text(copy.title),
                subtitle: Text(
                  '${copy.location.isEmpty ? "Sem estante" : copy.location} · ${copy.id.substring(0, 6)}',
                ),
                value: selected.contains(copy.id),
                onChanged:
                    !selected.contains(copy.id) && selected.length == c.limit
                    ? null
                    : (v) => setState(() {
                        if (v == true) {
                          selected.add(copy.id);
                        } else {
                          selected.remove(copy.id);
                        }
                      }),
              );
            },
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: busy || selected.isEmpty
                  ? null
                  : () => run(() async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Mover ${selected.length} exemplares?'),
                          content: Text(
                            '${c.collections.firstWhere((e) => e.id == target).name} · ${shelf.isEmpty ? "Sem estante" : shelf}',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Mover'),
                            ),
                          ],
                        ),
                      );
                      if (yes != true) return;
                      await c.moveSelected(target, selected, shelf);
                      selected.clear();
                      if (context.mounted) Navigator.pop(context);
                    }),
              child: Text('Mover selecionados (${selected.length})'),
            ),
          ),
        ),
      ),
    );
  }
}
