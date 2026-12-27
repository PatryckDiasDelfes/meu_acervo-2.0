import 'package:meu_acervo/features/collection/presentation/controllers/library_list_appearance_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/library_list_appearance_scope.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/financial_report_controller.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_filters.dart';
import 'package:meu_acervo/shared/widgets/library_notice.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:meu_acervo/shared/widgets/library_screen.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';

import 'pages/collector_page.dart';
import 'controllers/collector.dart';
import 'pages/organize_page.dart';
import '../../catalog/presentation/pages/scan_page.dart';
import '../../catalog/data/book_lookup.dart';
import '../data/backup_files.dart';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

import 'controllers/book_list_controller.dart';
import 'pages/book_details_page.dart';
import 'pages/book_form_page.dart';
import 'widgets/book_cover.dart';
import 'controllers/organizer.dart';
import 'widgets/organization_feedback.dart';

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
  int get columns => c.display.columns;
  ReadingFilter? _readingFilter;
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
      MaterialPageRoute(
        builder: (_) => BookDetailsPage(
          widget.library,
          group,
          readingId: c.readingId(group.first),
        ),
      ),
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
          removePersonalCover: copy == null
              ? null
              : () async {
                  await widget.library.removePersonalCover(copy.id);
                  await c.load();
                  if (mounted) setState(() {});
                },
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
    await _perform(
      () => c.save(
        details,
        copy?.id,
        clearDraft: copy == null && seed == null && isbn == null,
      ),
    );
    if (!mounted || c.error != null) return;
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
                _perform(() => c.restoreCopy(id, copy.id));
              }
            },
          ),
        ),
      );
    }
  }

  bool _exporting = false;
  Future<void> _export() async {
    if (_exporting) return;
    _exporting = true;
    try {
      final message = await saveBackupFiles('meu-acervo-visitante', c.copies!);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _exporting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = c.canEdit;
    final groups = c.visibleWithReadingFilter(_readingFilter);
    return LibraryScreen(
      name: c.selected.name,
      actions: [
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
          TextButton(onPressed: widget.onSignIn, child: Text(widget.exitLabel)),
      ],
      empty: !c.busy && c.error == null && c.copies?.isEmpty == true,
      add: canEdit ? _edit : null,
      view: LibraryListAppearanceScope(
        scope: 'guest:',
        collection: c.selected.id,
        builder: (appearance, editAppearance) =>
            _buildLibraryView(groups, canEdit, appearance, editAppearance),
      ),
    );
  }

  LibraryView _buildLibraryView(
    List<List<GuestCopy>> groups,
    bool canEdit,
    LibraryListAppearanceController? appearance,
    VoidCallback? editAppearance,
  ) => LibraryView(
    columns: columns,
    grid: c.grid,
    detailed: appearance?.appearance.detailed ?? false,
    count: groups.length,
    title: (i) => groups[i].first.title,
    cover: (i, width) =>
        BookCover(widget.library, groups[i].first, width: width),
    open: (i) => canEdit ? () => _details(groups[i]) : null,
    subtitle: (i) {
      final group = groups[i];
      final copy = group.first;
      if (!c.grid && appearance != null) {
        return appearance.caption(
          readingId: appearance.appearance.showsReading
              ? c.readingId(copy)
              : null,
          author: copy.author,
          copies: group.length,
          shelves: group.map((copy) => copy.location),
        );
      }
      return bookSubtitle(
        author: copy.author,
        copies: group.length,
        shelf: copy.location,
      );
    },
    header: [
      LibraryHeader(
        status: 'Salvo neste dispositivo',
        debounceSearch: false,
        editAppearance: editAppearance,
        collections: {for (final item in c.collections) item.id: item.name},
        selected: c.selected.id,
        count: c.copies?.length ?? 0,
        select: canEdit
            ? (id) => _perform(() async {
                _readingFilter = null;
                await c.select(
                  c.collections.firstWhere((item) => item.id == id),
                );
              })
            : null,
        create: canEdit ? _createCollection : null,
        batch: canEdit ? _batch : null,
        organize: canEdit
            ? () async {
                final result = await Navigator.push<OrganizationResult>(
                  context,
                  MaterialPageRoute(builder: (_) => OrganizePage(c)),
                );
                if (!mounted) return;
                if (result != null) {
                  showOrganizationUndo(
                    context,
                    result,
                    refresh: () => _perform(c.load),
                  );
                }
                await _perform(c.load);
              }
            : null,
        summary: canEdit
            ? () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SummaryPage(
                    FinancialReportController(
                      c.copies!,
                      collections: c.collections,
                      selected: c.selected.id,
                      load: (id) => widget.library.load(collectionId: id),
                    ),
                  ),
                ),
              )
            : null,
        empty: !c.busy && c.error == null && c.copies?.isEmpty == true,
        searchable: c.copies?.isNotEmpty == true,
        query: c.filter,
        search: (v) => setState(() => c.filter = v.toLowerCase()),
        shelves: c.locations,
        shelf: c.shelf,
        filter: (v) => setState(() => c.shelf = v),
        descending: c.descending,
        sort: () => setState(c.toggleSort),
        grid: c.grid,
        toggle: () => setState(c.toggleGrid),
        columns: columns,
        resize: (n) => setState(() => c.display.changeColumns(n)),
        messages: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: canEdit
                  ? () => setState(() => c.setGroupBySeries(!c.groupBySeries))
                  : null,
              icon: Icon(
                c.groupBySeries
                    ? Icons.menu_book_outlined
                    : Icons.collections_bookmark_outlined,
              ),
              label: Text(
                c.groupBySeries ? 'Agrupar por edição' : 'Agrupar por série',
              ),
            ),
          ),
          if (c.groupBySeries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '${c.copies!.where((copy) => copy.inventory.series.trim().isNotEmpty).map((copy) => copy.inventory.series.trim().toLowerCase()).toSet().length} séries identificadas · '
                '${c.copies!.where((copy) => copy.inventory.series.trim().isNotEmpty).length} exemplares classificados',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (c.copies?.isNotEmpty == true)
            BookReadingFilters(
              key: ValueKey(c.selected.id),
              scope: 'guest:',
              collectionId: c.selected.id,
              query: c.filter,
              shelf: c.shelf,
              onRestoreSearchAndShelf: (query, shelf) {
                c.filter = query;
                c.shelf = shelf;
              },
              count: groups.length,
              clearSearchAndShelf: () {
                c.filter = '';
                c.shelf = null;
              },
              onFilter: (value) => setState(() => _readingFilter = value),
            ),
          if (widget.notice case final notice?) Text(notice),
          LibraryResultsState(
            loading: c.busy,
            error: c.error,
            retry: () => _perform(c.load),
          ),
        ],
      ),
      if (!c.busy &&
          c.error == null &&
          c.copies?.isNotEmpty == true &&
          groups.isEmpty)
        const LibraryNotice(message: 'Nenhum livro encontrado.'),
    ],
  );
}
