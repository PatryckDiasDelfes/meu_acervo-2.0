import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_dialog.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_page_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/transfer_dialog.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/manual_edition_dialog.dart';
import 'package:meu_acervo/shared/widgets/library_screen.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';

import '../widgets/library_account_menu.dart';
import '../widgets/workspace_catalog_dialog.dart';
import '../widgets/workspace_edition_flow.dart';
import '../widgets/workspace_inventory_flow.dart';
import '../widgets/workspace_library_view.dart';
import '../widgets/workspace_registration_dialogs.dart';
import '../widgets/authenticated_registration_form_dialog.dart';
import '../widgets/workspace_sync_action.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage>
    with WidgetsBindingObserver {
  late final WorkspacePageController _controller;

  void _controllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.handleLifecycle(state);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = WorkspacePageController.fromContext(context)
      ..addListener(_controllerChanged)
      ..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller
      ..removeListener(_controllerChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _createAcervo() =>
      WorkspaceRegistrationDialogs.createCollection(context);

  Future<void> _addManual({
    ExternalEdition? suggestion,
    String? initialIsbn,
  }) async {
    final library = _controller.library;
    final contributions = _controller.contributions;
    final saved = await showDialog<Edition>(
      context: context,
      builder: (_) {
        final dialog = ManualEditionDialog(
          suggestion: suggestion,
          initialIsbn: initialIsbn ?? _controller.isbnFromQuery,
          initialCategory: suggestion == null ? null : library.searchCategory,
        );
        if (_controller.store == null) return dialog;
        return Provider<ContributionsRepository>.value(
          value: contributions!,
          child: dialog,
        );
      },
    );
    if (!mounted || saved == null) return;
    _controller.query.text = saved.title;
    library.query = saved.title;
    library.searchCategory = null;
    await library.search();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Título privado salvo.')));
    if (library.selected != null) await _register(saved);
  }

  Future<void> _lookupExternal(LibraryController library, String isbn) async {
    if (!identical(library, _controller.library)) return;
    try {
      final result = await _controller.lookupExternal(isbn);
      if (!mounted || !result.current) return;
      if (result.edition == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ISBN não encontrado nas fontes externas. Você pode cadastrar manualmente.',
            ),
          ),
        );
      } else {
        await _addManual(suggestion: result.edition);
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
    }
  }

  Future<void> _cover(Edition edition) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CoverDialog(edition: edition, api: _controller.api),
    );
    if (mounted) _controller.coverPreviews.invalidate(edition.id);
  }

  Future<void> _correct(Edition edition) async {
    final sent = await showDialog<Edition>(
      context: context,
      builder: (_) => ManualEditionDialog(correction: edition),
    );
    if (mounted && sent != null) context.push('/solicitacoes');
  }

  Future<void> _requestPublication(Edition edition) async {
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
      await _controller.requestPublication(edition);
      if (mounted) context.push('/solicitacoes');
    } on LibraryFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _register(Edition edition) async {
    final library = _controller.library;
    final target = library.selected;
    if (target == null) return;
    try {
      final existing = await library.editionCopies(target, edition, firstOnly: true);
      if (!mounted || library.selected?.id != target.id) return;
      if (existing.isNotEmpty) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Edição já cadastrada'),
            content: Text('Já existem exemplares de ${edition.title} neste acervo. Deseja adicionar mais?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Adicionar exemplar')),
            ],
          ),
        );
        if (!mounted || proceed != true) return;
      }
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => AuthenticatedRegistrationFormDialog(
          edition: edition,
          library: library,
          registration: _controller.registration,
        ),
      );
      if (!mounted || saved != true) return;
      if (_controller.catalogDialogOpen) Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${edition.title} salvo em ${target.name}.')),
      );
    } on LibraryFailure catch (failure) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível preparar o cadastro.')),
      );
    }
  }

  Future<bool> _editCopy(
    Copy copy,
    Map<String, dynamic> inventory,
  ) async {
    final library = _controller.library;
    final target = library.selected;
    if (target == null) return false;
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => AuthenticatedRegistrationFormDialog(
          edition: copy.edition,
          library: library,
          registration: _controller.registration,
          initialInventory: inventory,
          editingCopyId: copy.id,
        ),
      );
      if (!mounted || saved != true) return false;
      await library.loadCopies(preserveVisible: true);
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exemplar atualizado em ${target.name}.')),
      );
      return true;
    } on LibraryFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
      return false;
    }
  }

  Future<void> _transfer(Acervo acervo) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => TransferDialog(api: _controller.api, acervo: acervo),
    );
    if (mounted) await _controller.refreshAfterTransfer(changed == true);
  }

  Future<void> _signOut() async {
    try {
      await _controller.signOut();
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
    try {
      await _controller.synchronize(
        confirmCancellation: (conflict) => showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Alteração recusada'),
            content: Text(
              '${conflict ?? 'A alteração foi recusada.'}\nCancelar remove somente esta alteração da fila. A lista será atualizada ao sincronizar.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Tentar de novo'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Cancelar alteração'),
              ),
            ],
          ),
        ),
      );
    } on LibraryFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = _controller.library;
    final store = _controller.store;
    context.select<LibraryController, Object>(
      (value) => (
        value,
        value.selected,
        value.acervos,
        value.collection,
        value.filter,
        value.collectionCategory,
        value.isLoadingAcervos,
        value.isLoadingCollection,
        value.acervoError,
        value.collectionError,
      ),
    );

    final preview = _controller.preview;
    return LibraryScreen(
      name: preview?.collection.name ?? library.selected?.name ?? 'Meu Acervo',
      actions: [
        if (store != null) WorkspaceSyncAction(store: store, onPressed: _sync),
        if (_controller.display.shortcut case final route?)
          IconButton(
            tooltip: WorkspacePageController.shortcuts[route]!,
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
      view: preview == null
          ? _acervoPanel(library)
          : LibraryView(
              header: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Prévia do acervo. A sincronização habilita a organização dos livros.',
                  ),
                ),
                if (store != null)
                  ListenableBuilder(
                    listenable: store,
                    builder: (context, _) {
                      if (store.syncing) {
                        return const LinearProgressIndicator();
                      }
                      if (store.syncError case final error?) {
                        return TextButton(
                          onPressed: _sync,
                          child: Text('$error Tentar sincronizar'),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
              ],
              grid: _controller.display.grid,
              columns: _controller.display.columns,
              count: preview.items.length,
              title: (index) => preview.items[index].edition.title,
              subtitle: (index) => preview.items[index].edition.author ?? '',
              cover: (_, width) => SizedBox(
                width: width,
                height: width * 1.4,
                child: const Icon(Icons.menu_book_outlined),
              ),
              open: (_) => null,
            ),
      empty: preview == null && _controller.isEmpty,
      add: library.selected == null || preview != null
          ? null
          : () => _openCatalog(library),
    );
  }

  Future<void> _editShortcut() async {
    final route = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Atalho da barra'),
        children: [
          for (final item in WorkspacePageController.shortcuts.entries)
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
    try {
      await _controller.changeShortcut(route);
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

  Future<void> _inventory(LibraryController library, bool organize) =>
      WorkspaceInventoryFlow.openInventory(
        context: context,
        library: library,
        store: _controller.store,
        organize: organize,
        onBusyChanged: _controller.setWorking,
      );

  Future<void> _scanBatch(LibraryController library) =>
      WorkspaceInventoryFlow.scanBatch(
        context: context,
        library: library,
        store: _controller.store,
        onBusyChanged: _controller.setWorking,
        register: _register,
        addManual: _addManual,
      );

  LibraryView _acervoPanel(LibraryController library) => WorkspaceLibraryView(
    library: library,
    store: _controller.store,
    display: _controller.display,
    working: _controller.working,
    empty: _controller.isEmpty,
    createAcervo: _createAcervo,
    scanBatch: library.selected == null || _controller.working
        ? null
        : () => _scanBatch(library),
    organize: library.selected == null || _controller.working
        ? null
        : () => _inventory(library, true),
    summary: library.selected == null || _controller.working
        ? null
        : () => _inventory(library, false),
    openDetails: (edition) => _details(library, edition),
    openLocal: () => context.push('/acervo-local'),
    toggleGrid: () => _controller.changeGrid(!_controller.display.grid),
    resizeColumns: _controller.changeColumns,
  ).build();

  Future<void> _details(LibraryController library, Edition edition) =>
      WorkspaceEditionFlow.openDetails(
        context: context,
        library: library,
        edition: edition,
        store: _controller.store,
        register: _register,
        cover: _cover,
        editMetadata: _correct,
        editCopy: _editCopy,
      );

  Future<void> _openCatalog(LibraryController library) async {
    if (_controller.catalogDialogOpen) return;
    _controller.setCatalogDialogOpen(true);
    _controller.ensureCatalog();
    try {
      await showWorkspaceCatalogDialog(
        context: context,
        library: library,
        query: _controller.query,
        busy: _controller.externalBusy,
        manual: _addManual,
        lookup: _lookupExternal,
        cover: _cover,
        correct: _correct,
        register: _register,
        publish: _requestPublication,
      );
    } finally {
      _controller.setCatalogDialogOpen(false);
    }
  }
}
