import 'package:meu_acervo/shared/widgets/library_notice.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'library_app_bar.dart';

/// Both sessions supply data and commands. This is the only library layout.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.name,
    required this.actions,
    required this.empty,
    required this.add,
    required this.view,
  });
  final String name;
  final List<Widget> actions;
  final bool empty;
  final VoidCallback? add;
  final Widget view;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LibraryAppBar(name: name, actions: actions),
    floatingActionButton: add == null
        ? null
        : FloatingActionButton.extended(
            onPressed: add,
            icon: const Icon(Icons.add),
            label: Text(empty ? 'Adicionar primeiro livro' : 'Adicionar livro'),
          ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: view,
      ),
    ),
  );
}

class LibraryHeader extends StatefulWidget {
  const LibraryHeader({
    super.key,
    required this.status,
    required this.collections,
    required this.selected,
    required this.count,
    required this.select,
    required this.create,
    required this.batch,
    required this.organize,
    required this.summary,
    required this.empty,
    required this.searchable,
    required this.query,
    required this.search,
    required this.shelves,
    required this.shelf,
    required this.filter,
    required this.descending,
    required this.sort,
    required this.grid,
    required this.toggle,
    required this.columns,
    required this.resize,
    this.messages = const [],
    this.editAppearance,
    this.debounceSearch = true,
  });
  final String status, query;
  final Map<String, String> collections;
  final String? selected, shelf;
  final int count, columns;
  final bool empty, searchable, descending, grid;
  final VoidCallback? create, batch, organize, summary, editAppearance;
  final VoidCallback sort, toggle;
  final ValueChanged<int> resize;
  final ValueChanged<String>? select;
  final ValueChanged<String> search;
  final ValueChanged<String?> filter;
  final Iterable<String> shelves;
  final List<Widget> messages;
  final bool debounceSearch;
  @override
  State<LibraryHeader> createState() => _LibraryHeaderState();
}

class _LibraryHeaderState extends State<LibraryHeader> {
  static const _searchDebounce = Duration(milliseconds: 300);
  Timer? timer;
  late final field = TextEditingController(text: widget.query);
  @override
  void didUpdateWidget(LibraryHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.query != widget.query) {
      timer?.cancel();
      timer = null;
      if (field.text != widget.query) field.text = widget.query;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    field.dispose();
    super.dispose();
  }

  void submit(String text) {
    timer?.cancel();
    timer = null;
    widget.search(text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          w.status,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (w.batch != null || w.organize != null || w.summary != null)
          Wrap(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: w.batch,
                label: const Text('Lote'),
              ),
              TextButton.icon(
                icon: const Icon(Icons.shelves),
                onPressed: w.organize,
                label: const Text('Organizar'),
              ),
              TextButton.icon(
                icon: const Icon(Icons.bar_chart),
                onPressed: w.summary,
                label: const Text('Resumo'),
              ),
            ],
          ),
        Row(
          children: [
            Expanded(
              child: DropdownButton<String>(
                isExpanded: true,
                value: w.collections.containsKey(w.selected)
                    ? w.selected
                    : null,
                items: [
                  for (final item in w.collections.entries)
                    DropdownMenuItem(
                      value: item.key,
                      child: Text(
                        item.key == w.selected
                            ? '${w.count} exemplares · Trocar acervo'
                            : item.value,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: w.select == null
                    ? null
                    : (id) {
                        if (id != null && id != w.selected) w.select!(id);
                      },
              ),
            ),
            if (w.editAppearance case final edit?)
              IconButton(
                tooltip: 'Aparência da lista',
                onPressed: edit,
                icon: const Icon(Icons.tune),
              ),
            IconButton(
              tooltip: 'Novo acervo',
              onPressed: w.create,
              icon: const Icon(Icons.create_new_folder_outlined),
            ),
          ],
        ),
        if (w.searchable) ...[
          TextFormField(
            key: const ValueKey('library-search-field'),
            controller: field,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Buscar no meu acervo',
              hintText: 'Título, autor, ISBN ou estante',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Limpar busca',
                onPressed: () {
                  field.clear();
                  submit('');
                },
                icon: const Icon(Icons.close),
              ),
              filled: true,
              fillColor: colors.surfaceContainerLow,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.primary, width: 2),
              ),
            ),
            onFieldSubmitted: submit,
            onChanged: (text) {
              timer?.cancel();
              if (w.debounceSearch) {
                timer = Timer(_searchDebounce, () => submit(text));
              } else {
                submit(text);
              }
            },
          ),
          const SizedBox(height: 8),
        ],
        ...w.messages,
        if (w.empty) const LibraryNotice(message: 'Seu acervo está vazio.'),
        if (w.searchable) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              PopupMenuButton<({String? name})>(
                tooltip: 'Filtrar por estante',
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: (name: null),
                    child: Text('Todas as estantes'),
                  ),
                  const PopupMenuItem(
                    value: (name: ''),
                    child: Text('Sem estante'),
                  ),
                  for (final name in w.shelves)
                    PopupMenuItem(value: (name: name), child: Text(name)),
                ],
                onSelected: (v) => w.filter(v.name),
                child: Chip(
                  label: Text(
                    w.shelf == '' ? 'Sem estante' : w.shelf ?? 'Estantes',
                  ),
                  avatar: Icon(
                    w.shelf == null ? Icons.filter_list : Icons.check,
                  ),
                  backgroundColor: w.shelf == null
                      ? null
                      : colors.primaryContainer,
                  labelStyle: w.shelf == null
                      ? null
                      : TextStyle(color: colors.onPrimaryContainer),
                  side: w.shelf == null
                      ? null
                      : BorderSide(color: colors.primary.withValues(alpha: .4)),
                ),
              ),
              ActionChip(
                label: Text(w.descending ? 'Título Z–A' : 'Título A–Z'),
                onPressed: w.sort,
              ),
              IconButton(
                tooltip: w.grid ? 'Mostrar em lista' : 'Mostrar em grade',
                icon: Icon(w.grid ? Icons.list : Icons.grid_view),
                onPressed: w.toggle,
              ),
              if (w.grid)
                Semantics(
                  label: 'Colunas da grade',
                  child: DropdownButton<int>(
                    value: w.columns,
                    items: [
                      for (final n in [2, 3, 4])
                        DropdownMenuItem(value: n, child: Text('$n colunas')),
                    ],
                    onChanged: (n) {
                      if (n != null) w.resize(n);
                    },
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
