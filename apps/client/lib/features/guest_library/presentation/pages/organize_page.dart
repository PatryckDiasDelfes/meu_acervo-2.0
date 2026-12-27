import 'package:meu_acervo/shared/widgets/collection_selector.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/guest_library.dart';
import '../../domain/library_organization.dart';
import '../widgets/remove_shelf_dialog.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';

export 'summary_page.dart';

class OrganizePage extends StatefulWidget {
  const OrganizePage(this.controller, {super.key});
  final Organizer controller;
  @override
  State<OrganizePage> createState() => _OrganizePageState();
}

class _OrganizePageState extends State<OrganizePage> {
  Organizer get c => widget.controller;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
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
        _messenger.currentState?.showSnackBar(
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
          decoration: const InputDecoration(labelText: 'Nome da estante'),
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

  Future<void> removeShelf() async {
    final name = shelf;
    final confirmed = await confirmShelfRemoval(context, name);
    if (!mounted || confirmed != true) return;
    await run(() async {
      await c.removeShelf(target, name);
      names = await c.shelves(target);
      shelf = '';
    });
  }

  Future<void> tagSelected() => run(() async {
    var tag = '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Etiquetar ${selected.length} exemplares?'),
        scrollable: true,
        content: TextFormField(
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Etiqueta'),
          onChanged: (text) => tag = text.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (tag.isNotEmpty) Navigator.pop(context, tag);
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (value == null || !mounted) return;
    final undo = await c.tagSelected(Set.of(selected), value);
    if (mounted) {
      Navigator.pop(context, (
        undo: undo,
        message: 'Etiqueta aplicada.',
        undoMessage: 'Etiquetas anteriores restauradas.',
      ));
    }
  });

  Future<void> updateConditionSelected() => run(() async {
    final selectedCopies = c.copies!
        .where((copy) => selected.contains(copy.id))
        .toList();
    final values = selectedCopies.map((copy) => copy.condition).toSet();
    var condition = values.length == 1 ? values.single : '';
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Editar conservação de ${selected.length} exemplares'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'A alteração será aplicada a todos os exemplares selecionados. '
              'Deixe vazio para limpar a conservação.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: condition,
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: 'Conservação',
                hintText: values.length > 1 ? 'Valores diferentes' : null,
              ),
              onChanged: (value) => condition = value.trim(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, condition),
            child: const Text('Revisar e aplicar'),
          ),
        ],
      ),
    );
    if (value == null || !mounted) return;
    final undo = await c.updateConditionSelected(Set.of(selected), value);
    if (mounted) {
      Navigator.pop(context, (
        undo: undo,
        message: 'Conservação atualizada.',
        undoMessage: 'Conservação anterior restaurada.',
      ));
    }
  });

  Future<void> updateSeriesSelected() => run(() async {
    var series = '';
    var volumeText = '1';
    var totalText = '';
    final selectedCopies = c.copies!
        .where((copy) => selected.contains(copy.id))
        .toList();
    final sameSeries = selectedCopies
        .map((copy) => copy.inventory.series)
        .toSet();
    final sameVolume = selectedCopies
        .map((copy) => copy.inventory.volume)
        .toSet();
    final sameTotal = selectedCopies
        .map((copy) => copy.inventory.total)
        .toSet();
    if (sameSeries.length == 1) series = sameSeries.single;
    if (sameVolume.length == 1 && sameVolume.single > 0) {
      volumeText = sameVolume.single.toString();
    }
    if (sameTotal.length == 1 && sameTotal.single > 0) {
      totalText = sameTotal.single.toString();
    }
    final result = await showDialog<(String, int, int)>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Editar série de ${selected.length} exemplares'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Os mesmos metadados serão aplicados a todos os exemplares selecionados. '
              'Deixe a série vazia para remover os dados de série.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: series,
              autofocus: true,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: 'Série',
                hintText: sameSeries.length > 1 ? 'Séries diferentes' : null,
              ),
              onChanged: (value) => series = value.trim(),
            ),
            TextFormField(
              initialValue: volumeText,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Volume',
                hintText: sameVolume.length > 1 ? 'Volumes diferentes' : null,
              ),
              onChanged: (value) => volumeText = value.trim(),
            ),
            TextFormField(
              initialValue: totalText,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Total de volumes (opcional)',
                hintText: sameTotal.length > 1 ? 'Totais diferentes' : null,
              ),
              onChanged: (value) => totalText = value.trim(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final volume = series.isEmpty ? 0 : int.tryParse(volumeText);
              final total = series.isEmpty || totalText.isEmpty
                  ? 0
                  : int.tryParse(totalText);
              if (volume == null ||
                  total == null ||
                  (series.isNotEmpty &&
                      (volume < 1 ||
                          volume > 10000 ||
                          total < 0 ||
                          total > 10000 ||
                          (total > 0 && total < volume)))) {
                return;
              }
              Navigator.pop(dialog, (series, volume, total));
            },
            child: const Text('Revisar e aplicar'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    final undo = await c.updateSeriesSelected(
      Set.of(selected),
      result.$1,
      result.$2,
      result.$3,
    );
    if (mounted) {
      Navigator.pop(context, (
        undo: undo,
        message: 'Série e volumes atualizados.',
        undoMessage: 'Metadados anteriores restaurados.',
      ));
    }
  });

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
    return ScaffoldMessenger(
      key: _messenger,
      child: _buildOrganizer(context, _matches!),
    );
  }

  Widget _buildOrganizer(BuildContext context, List<GuestCopy> items) {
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
                    CollectionSelector(
                      label: 'Acervo de destino',
                      busy: busy,
                      value: target,
                      options: {
                        for (final item in c.collections) item.id: item.name,
                      },
                      onChanged: (v) => run(() async {
                        names = await c.shelves(v);
                        target = v;
                        shelf = '';
                      }),
                    ),
                    const SizedBox(height: 12),
                    ShelfSelector(
                      key: ValueKey(target),
                      label: 'Estante de destino',
                      options: {for (final name in names) name: name},
                      value: shelf,
                      onChanged: (v) => setState(() => shelf = v),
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
                        if (shelf.isNotEmpty)
                          TextButton(
                            onPressed: busy ? null : removeShelf,
                            child: const Text('Remover estante'),
                          ),
                      ],
                    ),
                    if (c.canTag)
                      TextButton.icon(
                        onPressed: selected.isEmpty || busy
                            ? null
                            : tagSelected,
                        icon: const Icon(Icons.label_outline),
                        label: const Text('Aplicar etiqueta'),
                      ),
                    TextButton.icon(
                      onPressed: selected.isEmpty || busy
                          ? null
                          : updateSeriesSelected,
                      icon: const Icon(Icons.collections_bookmark_outlined),
                      label: const Text('Editar série e volumes'),
                    ),
                    TextButton.icon(
                      onPressed: selected.isEmpty || busy
                          ? null
                          : updateConditionSelected,
                      icon: const Icon(Icons.edit_note_outlined),
                      label: const Text('Editar conservação'),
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
                    Semantics(
                      liveRegion: true,
                      child: Text('${selected.length} exemplares selecionados'),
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
                key: ValueKey(copy.id),
                title: Text(copy.title),
                subtitle: Text(
                  '${copy.location.isEmpty ? "Sem estante" : copy.location} · ${copy.id.length > 6 ? copy.id.substring(0, 6) : copy.id}',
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
                      final undo = await c.moveSelected(
                        target,
                        Set.of(selected),
                        shelf,
                      );
                      selected.clear();
                      if (context.mounted) {
                        Navigator.pop(context, (
                          undo: undo,
                          message: 'Exemplares movidos.',
                          undoMessage: 'Exemplares devolvidos à origem.',
                        ));
                      }
                    }),
              child: Text('Mover selecionados (${selected.length})'),
            ),
          ),
        ),
      ),
    );
  }
}
