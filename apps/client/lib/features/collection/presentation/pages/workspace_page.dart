import 'package:meu_acervo/features/collection/data/local/display_preferences.dart';

import '../controllers/registration_controller.dart';
import '../widgets/library_account_menu.dart';

import 'package:meu_acervo/shared/widgets/library_screen.dart';

import '../../data/offline_library.dart';
import '../../data/datasources/workspace_catalog_data_source.dart';
import '../../../contributions/data/datasources/contributions_remote_datasource.dart';
import '../../../contributions/data/repositories/rest_contributions_repository.dart';
import '../../../contributions/domain/repositories/contributions_repository.dart';

import 'package:go_router/go_router.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/library_display_controller.dart';


import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_dialog.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/registration_policy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/transfer_dialog.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';

import '../widgets/workspace_library_view.dart';
import '../widgets/workspace_catalog_dialog.dart';
import '../widgets/workspace_sync_action.dart';
import '../widgets/workspace_edition_flow.dart';
import '../widgets/workspace_inventory_flow.dart';
import '../widgets/workspace_registration_dialogs.dart';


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
  late final _display = LibraryDisplayController(
    DisplayPreferences(context.read<LibraryController>().accountId),
  );
  Future<void> _restoreDisplay() async {
    if (await _display.restore(_shortcuts.keys.toSet()) && mounted) {
      setState(() {});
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
    final pending = _display.changeShortcut(route);
    setState(() {});
    try {
      await pending;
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
    _restoreDisplay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store?.removeListener(changed);

    _externalBusy.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _createAcervo() =>
      WorkspaceRegistrationDialogs.createCollection(context);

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
      final edition = await WorkspaceCatalogDataSource(api).lookup(isbn);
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
      await WorkspaceCatalogDataSource(api).requestPublication(edition);
      if (mounted) context.push('/solicitacoes');
    } on LibraryFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _register(Edition edition) =>
      WorkspaceRegistrationDialogs.registerEdition(
        context: context,
        edition: edition,
        store: store,
        catalogDialogOpen: _catalogDialogOpen,
        openCatalog: () {
          if (mounted) _openCatalog(context.read<LibraryController>());
        },
      );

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
    // Catalog searches notify the same controller but only affect the dialog.
    context.select<LibraryController, Object>(
      (l) => (
        l,
        l.selected,
        l.acervos,
        l.collection,
        l.filter,
        l.collectionCategory,
        l.isLoadingAcervos,
        l.isLoadingCollection,
        l.acervoError,
        l.collectionError,
      ),
    );
    final library = context.read<LibraryController>();
    return LibraryScreen(
      name: library.selected?.name ?? 'Meu Acervo',
      actions: [
        if (store != null)
          WorkspaceSyncAction(store: store!, onPressed: _sync),
        if (_display.shortcut case final route?)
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
  Future<void> _inventory(LibraryController library, bool organize) =>
      WorkspaceInventoryFlow.openInventory(
        context: context,
        library: library,
        store: store,
        organize: organize,
        onBusyChanged: (value) {
          if (mounted) setState(() => _working = value);
        },
      );

    Future<void> _scanBatch(LibraryController library) =>
      WorkspaceInventoryFlow.scanBatch(
        context: context,
        library: library,
        store: store,
        onBusyChanged: (value) {
          if (mounted) setState(() => _working = value);
        },
        register: _register,
        addManual: _addManual,
      );

    Widget _acervoPanel(LibraryController library) => WorkspaceLibraryView(
    library: library,
    store: store,
    display: _display,
    working: _working,
    empty: _empty(library),
    createAcervo: _createAcervo,
    scanBatch: library.selected == null || _working
        ? null
        : () => _scanBatch(library),
    organize: library.selected == null || _working
        ? null
        : () => _inventory(library, true),
    summary: library.selected == null || _working
        ? null
        : () => _inventory(library, false),
    openDetails: (edition) => _details(library, edition),
    openLocal: () => context.push('/acervo-local'),
    toggleGrid: () => setState(() {
      _display.changeGrid(!_display.grid);
    }),
    resizeColumns: (columns) => setState(() {
      _display.changeColumns(columns);
    }),
  );

    Future<void> _details(LibraryController library, Edition edition) =>
      WorkspaceEditionFlow.openDetails(
        context: context,
        library: library,
        edition: edition,
        store: store,
        register: _register,
        cover: _cover,
      );

  Future<void> _openCopy(LibraryController library, Copy copy) =>
      WorkspaceEditionFlow.openCopy(
        context: context,
        library: library,
        store: store,
        copy: copy,
      );

    Future<void> _openCatalog(LibraryController library) async {
    if (_catalogDialogOpen) return;
    _catalogDialogOpen = true;
    _ensureCatalog(library);
    try {
      await showWorkspaceCatalogDialog(
        context: context,
        library: library,
        query: _query,
        busy: _externalBusy,
        manual: _addManual,
        lookup: _lookupExternal,
        cover: _cover,
        correct: _correct,
        register: _register,
        publish: _requestPublication,
      );
    } finally {
      _catalogDialogOpen = false;
    }
  }
}  }
}
