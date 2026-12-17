import '../widgets/library_account_menu.dart';

import 'package:meu_acervo/shared/widgets/library_screen.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

import '../../../loans/data/datasources/organization_remote_datasource.dart';
import '../../../loans/data/repositories/rest_organization_repository.dart';
import '../../data/offline_library.dart';
import '../../../contributions/data/datasources/contributions_remote_datasource.dart';
import '../../../contributions/data/repositories/rest_contributions_repository.dart';
import '../../../contributions/domain/repositories/contributions_repository.dart';
import '../controllers/account_inventory.dart';
import 'inventory_record_page.dart';
import '../../../guest_library/presentation/pages/organize_page.dart';
import '../../../loans/domain/repositories/organization_repository.dart';
import '../../../catalog/data/book_lookup.dart';
import '../../../catalog/presentation/pages/scan_page.dart';
import 'edition_details_page.dart';

import 'package:go_router/go_router.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_dialog.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_thumbnail.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/copy_actions_dialog.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/transfer_dialog.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';

import '../widgets/catalog_panel.dart';
import '../widgets/library_edit_dialog.dart';
import '../widgets/library_notice.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage>
    with WidgetsBindingObserver {
  OfflineLibrary? store;
  int revision = 0;
  void changed() {
    if (!mounted) return;
    final db = store!;
    if (db.revision != revision) {
      revision = db.revision;
      final c = context.read<LibraryController>();
      c.loadAcervos().then((_) {
        if (mounted) c.loadCopies();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      store?.resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      store?.pause();
    }
  }

  final _query = TextEditingController();
  bool _catalogStarted = false;
  bool _catalogDialogOpen = false;
  void _ensureCatalog(LibraryController library) {
    if (_catalogStarted) return;
    _catalogStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !library.isLoadingCatalog && library.catalog == null) {
        library.search();
      }
    });
  }

  final _externalBusy = ValueNotifier(false);
  static const _shortcuts = {
    '/paginometro': 'Paginômetro',
    '/mascote': 'Mascote',
    '/conta': 'Conta',
    '/emprestimos': 'Empréstimos',
  };
  late final _preferences = SharedPreferencesAsync();
  String? _shortcut;
  String get _shortcutKey =>
      'shortcut_${context.read<SessionController>().session?.user.id}';

  Future<void> _loadShortcut() async {
    try {
      final route = await _preferences.getString(_shortcutKey);
      if (mounted && _shortcuts.containsKey(route)) {
        setState(() => _shortcut = route);
      }
    } catch (_) {
      // The shortcut remains optional on devices without local preferences.
    }
  }

  Future<void> _editShortcut() async {
    final route = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Atalho da barra'),
        children: [
          for (final item in _shortcuts.entries)
            SimpleDialogOption(
              onPressed: () => context.pop(item.key),
              child: Text(item.value),
            ),
          SimpleDialogOption(
            onPressed: () => context.pop(''),
            child: const Text('Remover atalho'),
          ),
        ],
      ),
    );
    if (!mounted || route == null) return;
    setState(() => _shortcut = route.isEmpty ? null : route);
    try {
      await _preferences.setString(_shortcutKey, route);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível salvar o atalho neste dispositivo.',
            ),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store = context.read<OfflineLibrary?>();
    store?.addListener(changed);
    _loadShortcut();
    _loadDisplayMode();
  }

  bool _grid = false;
  int _preferredColumns = 3;

  String get _viewKey =>
      'collection_grid_${context.read<SessionController>().session?.user.id}';

  String get _columnsKey => '${_viewKey}_columns';

  Future<void> _loadDisplayMode() async {
    try {
      final grid = await _preferences.getBool(_viewKey);
      final columns = await _preferences.getInt(_columnsKey);
      if (!mounted) return;
      setState(() {
        _grid = grid ?? _grid;
        _preferredColumns = columns?.clamp(2, 4) ?? _preferredColumns;
      });
    } catch (_) {
      // Keep the default if local preferences are unavailable.
    }
  }

  Future<void> _setDisplayMode(bool grid) async {
    setState(() => _grid = grid);
    try {
      await _preferences.setBool(_viewKey, grid);
    } catch (_) {
      // The view can still be used without local preferences.
    }
  }

  Future<void> _setColumns(int columns) async {
    setState(() => _preferredColumns = columns);
    try {
      await _preferences.setInt(_columnsKey, columns);
    } catch (_) {
      // The view can still be used without local preferences.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store?.removeListener(changed);

    _externalBusy.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _createAcervo() async {
    final library = context.read<LibraryController>();
    final id = const Uuid().v4();
    await showDialog<bool>(
      context: context,
      builder: (_) => LibraryEditDialog(
        title: 'Novo acervo',
        label: 'Nome do acervo',
        maximumLength: 120,
        button: 'Criar acervo',
        validate: (value) => value.isEmpty ? 'Informe um nome.' : null,
        submit: (name) => library.createAcervo(id, name),
      ),
    );
  }

  Future<void> _addManual({
    ExternalEdition? suggestion,
    String? initialIsbn,
  }) async {
    final library = context.read<LibraryController>();
    final saved = await showDialog<Edition>(
      context: context,
      builder: (_) {
        final dialog = ManualEditionDialog(
          suggestion: suggestion,
          initialIsbn: initialIsbn,
          initialCategory: suggestion == null ? null : library.searchCategory,
        );
        if (store == null) return dialog;
        return Provider<ContributionsRepository>.value(
          value: RestContributionsRepository(
            ContributionsRemoteDataSource(store!),
          ),
          child: dialog,
        );
      },
    );
    if (!mounted || saved == null) return;
    _query.text = saved.title;
    library.query = saved.title;
    library.searchCategory = null;
    await library.search();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Título privado salvo.')));
    if (library.selected != null) await _register(saved);
  }

  Future<void> _lookupExternal(LibraryController library, String isbn) async {
    if (_externalBusy.value) return;
    final query = library.query;
    final category = library.searchCategory;
    final api = context.read<AcervoApi>();
    _externalBusy.value = true;
    try {
      final edition = await ExternalEdition.lookup(api, isbn);
      if (!mounted ||
          library.query != query ||
          library.searchCategory != category ||
          isbnCandidate(_query.text) != isbn ||
          library.catalog?.items.isEmpty != true) {
        return;
      }
      if (edition == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ISBN não encontrado nas fontes externas. Você pode cadastrar manualmente.',
            ),
          ),
        );
      } else {
        await _addManual(suggestion: edition);
      }
    } on LibraryFailure catch (error) {
      if (mounted) {
        final message = error.statusCode == 503
            ? 'Busca externa indisponível. Tente novamente ou cadastre manualmente.'
            : error.message;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível ler a sugestão externa.'),
          ),
        );
      }
    } finally {
      if (mounted) _externalBusy.value = false;
    }
  }

  Future<void> _cover(Edition edition) async {
    final api = context.read<AcervoApi>();
    final previews = context.read<CoverPreviewsController>();
    await showDialog<void>(
      context: context,
      builder: (_) => CoverDialog(edition: edition, api: api),
    );
    if (mounted) previews.invalidate(edition.id);
  }

  Future<void> _correct(Edition edition) async {
    final sent = await showDialog<Edition>(
      context: context,
      builder: (_) => ManualEditionDialog(correction: edition),
    );
    if (mounted && sent != null) context.push('/solicitacoes');
  }

  Future<void> _requestPublication(Edition edition) async {
    final api = context.read<AcervoApi>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Enviar para o catálogo global'),
        content: Text(
          'Após aprovação, os metadados de ${edition.title} ficarão visíveis no catálogo. Seus exemplares continuam privados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Enviar para análise'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await api.request(
        'catalog/contributions/${edition.workId}/publication',
        body: const {},
      );
      if (mounted) context.push('/solicitacoes');
    } on LibraryFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _register(Edition edition) async {
    final library = context.read<LibraryController>();
    final acervo = library.selected;
    if (acervo == null) return;
    final id = const Uuid().v4();
    final bool duplicate;
    try {
      duplicate = (await library.editionCopies(
        acervo,
        edition,
        firstOnly: true,
      )).isNotEmpty;
    } on LibraryFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (!mounted || library.selected?.id != acervo.id) return;
    final db = store;
    var shelf = '';
    final options = <String, String>{};
    if (db != null) {
      final rows =
          await db.request('collection/acervos/${acervo.id}/shelves') as List;
      for (final row in rows) {
        options[row['id']] = row['name'];
      }
      if (!mounted || library.selected?.id != acervo.id) return;
    }
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => LibraryEditDialog(
        title: duplicate ? 'Edição já cadastrada' : 'Adicionar ao acervo',
        subtitle: '${edition.title} · ${edition.label} · ${acervo.name}',
        extra: db == null
            ? null
            : ShelfSelector(
                value: '',
                options: options,
                onChanged: (v) => shelf = v,
              ),
        label: 'Quantidade',
        initialValue: '1',
        maximumLength: 4,
        keyboard: TextInputType.number,
        button: duplicate ? 'Adicionar exemplar' : 'Salvar no acervo',
        validate: (value) {
          final quantity = int.tryParse(value);
          return quantity == null || quantity < 1 || quantity > 1000
              ? 'Informe uma quantidade entre 1 e 1.000.'
              : null;
        },
        submit: (value) => library.register(
          acervo,
          id,
          edition,
          int.parse(value),
          initialShelf: shelf.isEmpty ? null : shelf,
        ),
      ),
    );
    if (mounted && added == true) {
      if (_catalogDialogOpen) Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${edition.title} salvo em ${acervo.name}.'),
          action: SnackBarAction(
            label: 'Adicionar outro',
            onPressed: () {
              if (mounted) _openCatalog(library);
            },
          ),
        ),
      );
    }
  }

  Future<void> _transfer(Acervo acervo) async {
    final library = context.read<LibraryController>();
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          TransferDialog(api: context.read<AcervoApi>(), acervo: acervo),
    );
    if (mounted && changed == true) await store?.sync();
    if (mounted) await library.loadCopies();
  }

  Future<void> _signOut() async {
    try {
      await context.read<SessionController>().signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível sair. Tente novamente.'),
          ),
        );
      }
    }
  }

  Future<void> _sync() async {
    final db = store!;
    if (db.canCancelMove) {
      final cancel = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Alteração recusada'),
          content: Text(
            '${db.conflict}\nCancelar remove somente esta alteração da fila. A lista será atualizada ao sincronizar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tentar de novo'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancelar alteração'),
            ),
          ],
        ),
      );
      if (!mounted || cancel == null) return;
      if (cancel) {
        try {
          await db.cancelRejectedMove();
        } on LibraryFailure catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(e.message)));
          }
        }
        return;
      }
    }
    await db.sync();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    return LibraryScreen(
      name: library.selected?.name ?? 'Meu Acervo',
      actions: [
        if (store != null)
          ListenableBuilder(
            listenable: store!,
            builder: (_, _) {
              final db = store!;
              return IconButton(
                tooltip:
                    db.conflict ??
                    (db.syncing
                        ? 'Sincronizando…'
                        : db.offline
                        ? 'Sem conexão · Tentar novamente'
                        : db.pending > 0
                        ? 'Salvo no aparelho · ${db.pending} pendente(s) · Sincronizar'
                        : 'Sincronizar acervo'),
                onPressed: db.syncing ? null : _sync,
                icon: Badge(
                  isLabelVisible: db.pending > 0 || db.conflict != null,
                  label: Text(db.conflict != null ? '!' : '${db.pending}'),
                  child: Icon(db.offline ? Icons.cloud_off : Icons.sync),
                ),
              );
            },
          ),
        if (_shortcut case final route?)
          IconButton(
            tooltip: _shortcuts[route]!,
            onPressed: () => context.push(route),
            icon: const Icon(Icons.bolt),
          ),
        LibraryAccountMenu(
          library: library,
          store: store,
          transfer: _transfer,
          signOut: _signOut,
          editShortcut: _editShortcut,
        ),
      ],
      view: _acervoPanel(library),
      empty: _empty(library),
      add: library.selected == null ? null : () => _openCatalog(library),
    );
  }

  bool _empty(LibraryController library) =>
      library.collection?.items.isEmpty == true &&
      library.filter.isEmpty &&
      library.collectionCategory == null &&
      store?.browse.shelf == null;

  bool _working = false;
  Future<void> _inventory(LibraryController library, bool organize) async {
    if (_working || library.selected == null) return;
    setState(() => _working = true);
    final account = AccountInventory(
      store ?? context.read<AcervoApi>(),
      store == null
          ? context.read<OrganizationRepository>()
          : RestOrganizationRepository(OrganizationRemoteDataSource(store!)),
      library,
    );
    try {
      await account.load(organize);
      if (!mounted || account.selected.id != library.selected?.id) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              organize ? OrganizePage(account) : SummaryPage(account.copies),
        ),
      );
      if (mounted && organize) store?.sync();
      if (mounted) await library.loadCopies();
    } on LibraryFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _scanBatch(LibraryController library) async {
    final target = library.selected;
    if (target == null || _working) return;
    final api = context.read<AcervoApi>();
    final codes = await scanBooks(context, batch: true);
    if (!mounted || codes == null) return;
    setState(() => _working = true);
    try {
      for (final isbn in codes) {
        if (!mounted || library.selected != target) return;
        final page = await library.repository.search(isbn, null, 0);
        if (!mounted || library.selected != target) return;
        final edition = page.items
            .where((e) => validIsbn(e.isbn ?? '') == isbn)
            .firstOrNull;
        if (edition != null) {
          await _register(edition);
        } else {
          ExternalEdition? suggestion;
          try {
            suggestion = await ExternalEdition.lookup(api, isbn);
          } on LibraryFailure catch (e) {
            if (e.statusCode != 503) rethrow;
          }
          if (!mounted || library.selected != target) return;
          await _addManual(suggestion: suggestion, initialIsbn: isbn);
        }
      }
    } on LibraryFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  LibraryView _acervoPanel(LibraryController library) {
    final items = library.collection?.items ?? const <Copy>[];
    final groups = library.visibleGroups;
    Copy at(int i) => groups[i].first;
    final browse = store?.browse;
    return LibraryView(
      grid: _grid,
      columns: _preferredColumns,
      count: groups.length,
      title: (i) => at(i).edition.title,
      subtitle: (i) {
        final copy = at(i);
        return [
          ?copy.edition.author,
          if (groups[i].length > 1)
            '${groups[i].length} exemplares'
          else
            copy.shelf ?? 'Sem estante',
        ].where((s) => s.isNotEmpty).join(' · ');
      },
      cover: (i, width) {
        final edition = at(i).edition;
        return SizedBox(
          width: width,
          height: width * 1.4,
          child: CoverThumbnail(
            editionId: edition.id,
            coverIsbn: edition.isPrivate && edition.externalCover
                ? edition.isbn
                : null,
            title: edition.title,
          ),
        );
      },
      open: (i) =>
          () => _details(library, at(i).edition),
      header: [
        LibraryHeader(
          status: 'Salvo neste dispositivo',
          collections: {for (final item in library.acervos) item.id: item.name},
          selected: library.selected?.id,
          count: browse?.count ?? items.length,
          select: (id) => library.select(
            library.acervos.firstWhere((item) => item.id == id),
          ),
          create: _createAcervo,
          batch: library.selected == null || _working
              ? null
              : () => _scanBatch(library),
          organize: library.selected == null || _working
              ? null
              : () => _inventory(library, true),
          summary: library.selected == null || _working
              ? null
              : () => _inventory(library, false),
          empty: _empty(library),
          searchable: !_empty(library) && library.selected != null,
          query: library.filter,
          search: (v) {
            library.filter = v;
            library.loadCopies();
          },
          shelves: store?.shelfNames(library.selected?.id) ?? const [],
          shelf: browse?.shelf,
          filter: (v) {
            browse?.selectShelf(v);
            library.loadCopies();
          },
          descending: browse?.descending ?? false,
          sort: () {
            browse?.reverse();
            library.loadCopies();
          },
          grid: _grid,
          toggle: () => _setDisplayMode(!_grid),
          columns: _preferredColumns,
          resize: _setColumns,
          messages: [
            if (_working || library.isLoadingAcervos && library.acervos.isEmpty)
              const LinearProgressIndicator(),
            if (library.collectionCategory case final category?)
              Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text(category.plural),
                  onDeleted: () {
                    library.collectionCategory = null;
                    library.loadCopies();
                  },
                ),
              ),
            if (library.acervoError case final message?) ...[
              LibraryNotice(message: message, retry: library.loadAcervos),
              TextButton.icon(
                onPressed: () => context.push('/acervo-local'),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Abrir acervo neste dispositivo'),
              ),
            ],
          ],
        ),
        if (library.collection?.items.isEmpty == true && !_empty(library))
          const ListTile(title: Text('Nenhum livro encontrado.')),
      ],
      footer: [
        if (library.isLoadingCollection) const LinearProgressIndicator(),
        if (library.collectionError case final message?)
          LibraryNotice(message: message, retry: library.loadCopies)
        else if (library.collection?.nextOffset != null &&
            !library.isLoadingCollection)
          TextButton(
            onPressed: () => library.loadCopies(append: true),
            child: const Text('Carregar mais exemplares'),
          ),
      ],
    );
  }

  Future<void> _details(LibraryController library, Edition edition) async {
    final acervo = library.selected;
    if (acervo == null) return;
    try {
      final copies = await library.editionCopies(acervo, edition);
      if (!mounted || acervo != library.selected) return;
      if (copies.isEmpty) {
        await store?.sync();
        if (mounted) await library.loadCopies();
        return;
      }
      final previews = context.read<CoverPreviewsController>();
      final choice = await Navigator.push<EditionChoice>(
        context,
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider.value(
            value: previews,
            child: EditionDetailsPage(copies),
          ),
        ),
      );
      if (!mounted || choice == null) return;
      switch (choice.action) {
        case EditionAction.archive:
          if (store == null) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Mover exemplar para a lixeira?'),
              content: Text(edition.title),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Voltar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Mover'),
                ),
              ],
            ),
          );
          if (!mounted || confirmed != true) return;
          await store!.archive(choice.copy.id, true);
          await library.loadCopies();
        case EditionAction.add:
          await _register(edition);
        case EditionAction.cover:
          await _cover(edition);
        case EditionAction.history:
          final record = InventoryRecord(
            store ?? context.read<AcervoApi>(),
            acervo.id,
            choice.copy.id,
          );
          final data = await record.load();
          if (mounted) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InventoryRecordPage(record, data),
              ),
            );
          }
        case EditionAction.edit:
          await _openCopy(library, choice.copy);
        case EditionAction.reading:
          final uri = Uri(
            path: '/leitura/capitulos',
            queryParameters: {'obra': edition.workId, 'titulo': edition.title},
          );
          if (mounted) context.push(uri.toString());
      }
    } on LibraryFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openCopy(LibraryController library, Copy copy) async {
    final acervo = library.selected;
    if (acervo == null) return;
    final previews = context.read<CoverPreviewsController>();
    final destination = await showDialog<Acervo>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: previews,
        child: Provider<OrganizationRepository>.value(
          value: store == null
              ? context.read<OrganizationRepository>()
              : RestOrganizationRepository(
                  OrganizationRemoteDataSource(store!),
                ),
          child: CopyActionsDialog(
            acervo: acervo,
            copy: copy,
            destinations: library.acervos
                .where((a) => a.id != acervo.id)
                .toList(),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (destination != null) {
      try {
        await library.move(acervo, copy, destination);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Exemplar movido para ${destination.name}.'),
            ),
          );
        }
      } on LibraryFailure catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    }
    if (mounted) await library.loadCopies();
  }

  Future<void> _openCatalog(LibraryController library) async {
    if (_catalogDialogOpen) return;
    _catalogDialogOpen = true;
    _ensureCatalog(library);
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Adicionar livro'),
              leading: IconButton(
                tooltip: 'Fechar catálogo',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CatalogPanel(
                      library: library,
                      query: _query,
                      busy: _externalBusy,
                      manual: _addManual,
                      lookup: _lookupExternal,
                      cover: _cover,
                      correct: _correct,
                      register: _register,
                      publish: _requestPublication,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      _catalogDialogOpen = false;
    }
  }
}
