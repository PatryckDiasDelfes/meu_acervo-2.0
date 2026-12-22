import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/isbn.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_gateway.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/authenticated_book_registration_controller.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';

import '../../domain/entities/acervo.dart';
import '../../domain/entities/copy.dart';

import 'package:meu_acervo/features/collection/domain/workspace_catalog.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_lifecycle_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_revision_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_sync_controller.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';

/// Owns workspace orchestration and view state; the page only binds UI flows.
class WorkspacePageController extends ChangeNotifier {
  WorkspacePageController({
    required this.store,
    required this.library,
    required this.display,
    required this.catalog,
    required this.api,
    required this.session,
    required this.coverPreviews,
    required this.contributions,
  }) {
    _revisionController = WorkspaceRevisionController(
      initialRevision: store?.revision ?? 0,
      onRevisionChanged: _reloadAfterRevision,
    );
    _lifecycleController = WorkspaceLifecycleController(store);
    final covers = RestCoverRepository(
      api,
      readCover: store?.readCover,
      storeCover: store?.storeCover,
    );
    registration = AuthenticatedBookRegistrationController(
      library: library,
      executor: AuthenticatedRegistrationGateway(api: api, covers: covers),
      loadShelves: (collectionId) async {
        final rows = await api.request(
          'collection/acervos/$collectionId/shelves',
        ) as List;
        return {
          for (final row in rows)
            row['id'] as String: row['name'] as String,
        };
      },
    );
  }

  factory WorkspacePageController.fromContext(BuildContext context) {
    final store = context.read<OfflineLibrary?>();
    return WorkspacePageController(
      store: store,
      library: context.read<LibraryController>(),
      display: context.read<LibraryDisplayController>(),
      catalog: context.read<WorkspaceCatalog>(),
      api: store ?? context.read<AcervoApi>(),
      session: context.read<SessionController>(),
      coverPreviews: context.read<CoverPreviewsController>(),
      contributions: store == null
          ? null
          : context.read<ContributionsRepository>(),
    );
  }

  final OfflineLibrary? store;
  final LibraryController library;
  final LibraryDisplayController display;
  final WorkspaceCatalog catalog;
  final AcervoApi api;
  final SessionController session;
  final CoverPreviewsController coverPreviews;
  final ContributionsRepository? contributions;
  late final AuthenticatedBookRegistrationController registration;

  final TextEditingController query = TextEditingController();
  final ValueNotifier<bool> externalBusy = ValueNotifier(false);
  late final WorkspaceRevisionController _revisionController;
  late final WorkspaceLifecycleController _lifecycleController;

  static const shortcuts = {
    '/paginometro': 'Paginômetro',
    '/mascote': 'Mascote',
    '/conta': 'Conta',
    '/emprestimos': 'Empréstimos',
  };

  bool _started = false;
  bool _disposed = false;
  bool _catalogStarted = false;
  bool _catalogDialogOpen = false;
  bool _working = false;

  ({Acervo collection, List<Copy> items})? _preview;
  String? _selectionBeforePreview;
  ({Acervo collection, List<Copy> items})? get preview =>
      library.collection?.items.isNotEmpty == true ? null : _preview;

  bool get working => _working;
  bool get catalogDialogOpen => _catalogDialogOpen;

  bool get isEmpty =>
      library.collection?.items.isEmpty == true &&
      library.filter.isEmpty &&
      library.collectionCategory == null &&
      store?.browse.shelf == null;

  String? get isbnFromQuery => isbnCandidate(query.text);

  void start() {
    if (_started) return;
    _started = true;
    store?.addListener(_onStoreChanged);
    unawaited(restoreDisplay());
    unawaited(_loadPreview());
  }

  Future<void> _loadPreview() async {
    try {
      final page = await store?.firstRemotePage();
      if (_disposed || page == null || store?.revision != 0) return;
      _selectionBeforePreview = library.selected?.id;
      _preview = page;
      notifyListeners();
    } catch (_) {
      // A preview is optional. The normal sync flow owns retry and errors.
    }
  }

  void _onStoreChanged() {
    if (_disposed || store == null) return;
    _revisionController.handle(store!.revision);
  }

  Future<void> _reloadAfterRevision() async {
    await library.loadAcervos();
    if (_disposed) return;
    final previewCollection = _preview?.collection.id;
    final match = library.acervos
        .where((item) => item.id == previewCollection)
        .firstOrNull;
    if (match != null &&
        library.selected?.id == _selectionBeforePreview &&
        library.collection?.items.isEmpty != false &&
        library.selected?.id != match.id) {
      await library.select(match);
    } else {
      await library.loadCopies(preserveVisible: true);
    }
    if (!_disposed && _preview != null) {
      _preview = null;
      notifyListeners();
    }
  }

  void handleLifecycle(AppLifecycleState state) {
    _lifecycleController.handle(state);
  }

  Future<void> restoreDisplay() async {
    final changed = await display.restore(shortcuts.keys.toSet());
    if (changed && !_disposed) notifyListeners();
  }

  Future<void> changeShortcut(String route) async {
    final pending = display.changeShortcut(route);
    notifyListeners();
    await pending;
  }

  void changeGrid(bool value) {
    unawaited(display.changeGrid(value));
    notifyListeners();
  }

  void changeColumns(int value) {
    unawaited(display.changeColumns(value));
    notifyListeners();
  }

  void setWorking(bool value) {
    if (_working == value || _disposed) return;
    _working = value;
    notifyListeners();
  }

  void setCatalogDialogOpen(bool value) {
    if (_catalogDialogOpen == value || _disposed) return;
    _catalogDialogOpen = value;
    notifyListeners();
  }

  void ensureCatalog() {
    if (_catalogStarted || _disposed) return;
    _catalogStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && !library.isLoadingCatalog && library.catalog == null) {
        unawaited(library.search());
      }
    });
  }

  Future<({bool current, ExternalEdition? edition})> lookupExternal(
    String isbn,
  ) async {
    if (externalBusy.value || _disposed) {
      return (current: false, edition: null);
    }
    final searchQuery = library.query;
    final category = library.searchCategory;
    externalBusy.value = true;
    try {
      final edition = await catalog.lookup(isbn);
      final current =
          !_disposed &&
          library.query == searchQuery &&
          library.searchCategory == category &&
          isbnCandidate(query.text) == isbn &&
          library.catalog?.items.isNotEmpty == true;
      return (current: current, edition: current ? edition : null);
    } on LibraryFailure {
      rethrow;
    } catch (_) {
      throw LibraryFailure('Não foi possível ler a sugestão externa.');
    } finally {
      externalBusy.value = false;
    }
  }

  Future<void> requestPublication(Edition edition) =>
      catalog.requestPublication(edition);

  Future<void> signOut() => session.signOut();

  Future<void> synchronize({
    required Future<bool?> Function(String? conflict) confirmCancellation,
  }) async {
    final currentStore = store;
    if (currentStore == null) return;
    await WorkspaceSyncController(currentStore)
        .synchronize(confirmCancellation: confirmCancellation);
  }

  Future<void> refreshAfterTransfer(bool changed) async {
    if (changed) await store?.sync();
    if (!_disposed) await library.loadCopies(preserveVisible: true);
  }

  @override
  void dispose() {
    _disposed = true;
    store?.removeListener(_onStoreChanged);
    externalBusy.dispose();
    registration.dispose();
    query.dispose();
    super.dispose();
  }
}
