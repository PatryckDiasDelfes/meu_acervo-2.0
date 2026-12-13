import '../../../guest_library/presentation/pages/collector_page.dart';
import '../../../guest_library/presentation/controllers/collector.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/data/inventory.dart';
import 'sync_page.dart';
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

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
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
import 'package:meu_acervo/shared/widgets/page_intro.dart';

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
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store?.resume();
  }

  final _filter = TextEditingController();
  final _query = TextEditingController();
  bool _showCatalog = false;
  bool _externalBusy = false;
  static const _shortcuts = {
    '/paginometro': 'Paginômetro',
    '/mascote': 'Mascote',
    '/conta': 'Conta',
    '/emprestimos': 'Empréstimos',
  };
  final _preferences = SharedPreferencesAsync();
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
  int _preferredColumns = 6;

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
        _preferredColumns = columns?.clamp(3, 6) ?? _preferredColumns;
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
    _filter.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _createAcervo() async {
    final library = context.read<LibraryController>();
    final id = const Uuid().v4();
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(
        title: 'Novo acervo',
        label: 'Nome do acervo',
        maximumLength: 120,
        button: 'Criar acervo',
        validate: (value) => value.isEmpty ? 'Informe um nome.' : null,
        submit: (name) => library.createAcervo(id, name),
      ),
    );
    if (mounted && created == true) _filter.clear();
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
    if (_externalBusy) return;
    final query = library.query;
    final category = library.searchCategory;
    final api = context.read<AcervoApi>();
    setState(() => _externalBusy = true);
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
      if (mounted) setState(() => _externalBusy = false);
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
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(
        title: duplicate ? 'Edição já cadastrada' : 'Adicionar ao acervo',
        subtitle: '${edition.title} · ${edition.label} · ${acervo.name}',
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
        submit: (value) =>
            library.register(acervo, id, edition, int.parse(value)),
      ),
    );
    if (mounted && added == true) {
      _filter.clear();
      setState(() => _showCatalog = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${edition.title} salvo em ${acervo.name}.'),
          action: SnackBarAction(
            label: 'Adicionar outro',
            onPressed: () {
              if (mounted) setState(() => _showCatalog = true);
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Acervo'),
        bottom: store == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: TextButton.icon(
                  onPressed: store!.syncing ? null : _sync,
                  icon: Icon(store!.offline ? Icons.cloud_off : Icons.sync),
                  label: Text(
                    store!.conflict ??
                        (store!.syncing
                            ? 'Sincronizando…'
                            : store!.pending > 0
                            ? 'Salvo no aparelho · ${store!.pending} pendente(s) · Sincronizar'
                            : store!.offline
                            ? 'Sem conexão · Tentar novamente'
                            : 'Sincronizar acervo'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
        actions: [
          IconButton(
            tooltip: 'Incorporar acervo local',
            icon: const Icon(Icons.playlist_add),
            onPressed: () async {
              await context.push('/incorporar-acervo');
              if (context.mounted) {
                await store?.sync();
                if (context.mounted) {
                  await context.read<LibraryController>().loadCopies();
                }
              }
            },
          ),
          if (_shortcut case final route?)
            IconButton(
              tooltip: _shortcuts[route]!,
              onPressed: () => context.push(route),
              icon: const Icon(Icons.bolt),
            ),
          PopupMenuButton<String>(
            tooltip: 'Configurações',
            onSelected: (value) async {
              if (value == 'trash') {
                final db = store!;
                final copies = db.trash;
                final id = await showModalBottomSheet<String>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: copies.isEmpty
                        ? const ListTile(title: Text('A lixeira está vazia.'))
                        : ListView.builder(
                            itemCount: copies.length,
                            itemBuilder: (_, i) => ListTile(
                              title: Text(copies[i]['edition']['title']),
                              subtitle: Text(
                                'Exemplar ${copies[i]['ordinal']}',
                              ),
                              trailing: TextButton(
                                onPressed: () =>
                                    Navigator.pop(ctx, copies[i]['id']),
                                child: const Text('Restaurar'),
                              ),
                            ),
                          ),
                  ),
                );
                if (id != null && context.mounted) {
                  try {
                    await db.archive(id, false);
                    await library.loadCopies();
                  } on LibraryFailure catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  }
                }
              } else if (value == 'collector') {
                final db = store!;
                final all = db.books;
                final versions = {
                  for (final row in all)
                    "${row['registrationId']}:${row['ordinal']}":
                        (row['copyVersion'] ?? 0) as int,
                };
                final rows = [
                  for (final row in all)
                    GuestCopy(
                      id: "${row['registrationId']}:${row['ordinal']}",
                      title: row['edition']['title'],
                      author: row['edition']['author'] ?? '',
                      isbn: row['edition']['isbn'] ?? '',
                      location: [
                        row['library'],
                        row['shelf'],
                      ].whereType<String>().join(' • '),
                      inventory: Inventory.fromJson(row['inventory'] ?? {}),
                    ),
                ];
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CollectorPage(
                      Collector(
                        rows,
                        db.saveCollector,
                        annotate: (id, tag, position) async {
                          await db.revise(
                            id,
                            tag: tag,
                            position: position,
                            expected: versions[id],
                          );
                          versions[id] = versions[id]! + 1;
                        },
                      ),
                      () async => db.annotations,
                    ),
                  ),
                );
              } else if (value == 'sync') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SyncPage(store!)),
                );
              } else if (value == 'exit') {
                await _signOut();
              } else if (value == 'local') {
                await context.push('/acervo-local');
              } else if (value == 'account') {
                await context.push('/conta');
              } else if (value == 'shortcut') {
                await _editShortcut();
              } else if (value == 'premium-admin') {
                await context.push('/admin/premium');
              } else {
                final id = context.read<SessionController>().session?.user.id;
                if (id != null) {
                  await Clipboard.setData(ClipboardData(text: id));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Código copiado.')),
                    );
                  }
                }
              }
            },
            itemBuilder: (_) => [
              if (store != null)
                const PopupMenuItem(value: 'trash', child: Text('Lixeira')),
              if (store != null)
                const PopupMenuItem(
                  value: 'collector',
                  child: Text('Colecionador'),
                ),
              PopupMenuItem<String>(
                enabled: false,
                child: Text(
                  context.read<SessionController>().account ?? 'Minha conta',
                ),
              ),
              const PopupMenuItem(
                value: 'code',
                child: Text('Copiar código de conta'),
              ),
              const PopupMenuItem(
                value: 'local',
                child: Text('Acervo neste dispositivo'),
              ),
              const PopupMenuItem(
                value: 'account',
                child: Text('Conta e privacidade'),
              ),
              const PopupMenuItem(
                value: 'shortcut',
                child: Text('Personalizar atalho'),
              ),
              if (context.read<SessionController>().isPremiumAdmin)
                const PopupMenuItem(
                  value: 'premium-admin',
                  child: Text('Administração Premium'),
                ),
              if (store != null)
                const PopupMenuItem(
                  value: 'sync',
                  child: Text('Sincronização'),
                ),
              const PopupMenuItem(value: 'exit', child: Text('Sair da conta')),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 960;
            final acervo = _acervoPanel(library);
            final catalog = _catalogPanel(library);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: desktop ? 24 : 12,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      if (!desktop)
                        SegmentedButton<bool>(
                          selected: {_showCatalog},
                          segments: const [
                            ButtonSegment(value: false, label: Text('Acervo')),
                            ButtonSegment(
                              value: true,
                              label: Text('Adicionar livro'),
                            ),
                          ],
                          onSelectionChanged: (values) =>
                              setState(() => _showCatalog = values.single),
                        ),
                      if (!desktop) const SizedBox(height: 12),
                      Expanded(
                        child: desktop
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: acervo),
                                  const SizedBox(width: 20),
                                  Expanded(child: catalog),
                                ],
                              )
                            : _showCatalog
                            ? catalog
                            : acervo,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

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

  Widget _acervoPanel(LibraryController library) {
    final items = library.collection?.items ?? const <Copy>[];
    final groups = library.groups;
    final colors = Theme.of(context).colorScheme;
    return _Panel(
      title: 'Livros',
      action: OutlinedButton(
        onPressed: _createAcervo,
        child: const Text('Novo acervo'),
      ),
      children: [
        if (_working) const LinearProgressIndicator(),
        if (library.selected != null)
          Wrap(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Lote'),
                onPressed: _working ? null : () => _scanBatch(library),
              ),
              TextButton.icon(
                icon: const Icon(Icons.shelves),
                label: const Text('Organizar'),
                onPressed: _working ? null : () => _inventory(library, true),
              ),
              TextButton.icon(
                icon: const Icon(Icons.bar_chart),
                label: const Text('Resumo'),
                onPressed: _working ? null : () => _inventory(library, false),
              ),
            ],
          ),
        if (library.selected case final acervo?)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _transfer(acervo),
              icon: const Icon(Icons.import_export),
              label: const Text('Importar e exportar'),
            ),
          ),
        if (library.acervos.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(library.selected?.id),
            initialValue: library.selected?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Acervo'),
            items: [
              for (final item in library.acervos)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(item.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              if (id != null) {
                _filter.clear();
                library.select(
                  library.acervos.firstWhere((item) => item.id == id),
                );
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _filter,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: 'Título, autor, ISBN ou estante',
              counterText: '',
              suffixIcon: IconButton(
                tooltip: 'Buscar no acervo',
                icon: const Icon(Icons.search),
                onPressed: () => _searchCopies(library),
              ),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchCopies(library),
          ),
          _Categories(
            selected: library.collectionCategory,
            change: (category) {
              library.collectionCategory = category;
              library.loadCopies();
            },
          ),
        ],
        if (library.isLoadingAcervos && library.acervos.isEmpty)
          const LinearProgressIndicator()
        else if (library.acervoError case final message?) ...[
          _Notice(message: message, retry: library.loadAcervos),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/acervo-local'),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Abrir acervo neste dispositivo'),
            ),
          ),
        ] else if (library.selected == null)
          const _Notice(
            message: 'Crie um acervo para começar a guardar seus exemplares.',
          )
        else ...[
          if (library.collection?.items.isEmpty ?? false)
            if (library.filter.isEmpty && library.collectionCategory == null)
              FilledButton.icon(
                onPressed: _addManual,
                icon: const Icon(Icons.add),
                label: const Text('Adicionar primeiro livro'),
              )
            else
              const _Notice(message: 'Nenhum livro encontrado nessa seleção.'),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${items.length} ${items.length == 1 ? 'exemplar na seleção' : 'exemplares na seleção'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                selected: {_grid},
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? colors.secondary
                        : colors.surfaceContainerHigh,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? colors.onSecondary
                        : colors.onSurface,
                  ),
                ),
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(LucideIcons.grid2x2),
                    label: Text('Grade'),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(LucideIcons.list),
                    label: Text('Lista'),
                  ),
                ],
                onSelectionChanged: (selection) =>
                    _setDisplayMode(selection.single),
              ),
            ),
            if (_grid)
              Align(
                alignment: Alignment.centerLeft,
                child: DropdownButton<int>(
                  value: _preferredColumns,
                  items: [
                    for (final columns in [3, 4, 5, 6])
                      DropdownMenuItem(
                        value: columns,
                        child: Text('$columns colunas'),
                      ),
                  ],
                  onChanged: (columns) {
                    if (columns != null) _setColumns(columns);
                  },
                ),
              ),
            const SizedBox(height: 12),
          ],
          if (_grid && items.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.maxWidth / 122).floor().clamp(
                  2,
                  6,
                );
                final width =
                    (constraints.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 16,
                  children: [
                    for (final copy in items)
                      SizedBox(
                        key: ValueKey(copy.id),
                        width: width,
                        child: _CopyCard(
                          copy: copy,
                          onTap: () => _openCopy(library, copy),
                          onCover: () => _cover(copy.edition),
                        ),
                      ),
                  ],
                );
              },
            )
          else
            for (final group in groups.values)
              ListTile(
                key: ValueKey(group.first.edition.id),
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: SizedBox(
                  width: 40,
                  height: 56,
                  child: CoverThumbnail(
                    editionId: group.first.edition.id,
                    coverIsbn:
                        group.first.edition.isPrivate &&
                            group.first.edition.externalCover
                        ? group.first.edition.isbn
                        : null,
                    title: group.first.edition.title,
                  ),
                ),
                title: Text(group.first.edition.title),
                subtitle: Text(
                  [
                    ?group.first.edition.author,
                    group.first.edition.label,
                    ?group.first.edition.isbn,
                    if (group.length == 1)
                      group.first.shelf ?? 'Sem estante'
                    else
                      '${group.length} exemplares',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _details(library, group.first.edition),
              ),
          if (library.isLoadingCollection) const LinearProgressIndicator(),
          if (library.collectionError case final message?)
            _Notice(message: message, retry: library.loadCopies)
          else if (library.collection?.nextOffset != null &&
              !library.isLoadingCollection)
            TextButton(
              onPressed: () => library.loadCopies(append: true),
              child: const Text('Carregar mais exemplares'),
            ),
        ],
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
      }
    } on LibraryFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  void _searchCopies(LibraryController library) {
    library.filter = _filter.text.trim();
    library.loadCopies();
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

  Widget _catalogPanel(LibraryController library) {
    void search() {
      library.query = _query.text;
      library.search();
    }

    final isbn = isbnCandidate(library.query);
    return _Panel(
      title: 'Catálogo',
      action: OutlinedButton(
        onPressed: _addManual,
        child: const Text('Cadastrar manualmente'),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                maxLength: 200,
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    tooltip: 'Ler ISBN',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () async {
                      final result = await scanBooks(context);
                      if (!mounted || result == null || result.isEmpty) return;
                      _query.text = result.first;
                      library.query = result.first;
                      await library.search();
                      if (mounted &&
                          library.catalogError == null &&
                          library.catalog?.items.isEmpty == true &&
                          library.query == result.first) {
                        await _lookupExternal(library, result.first);
                      }
                    },
                  ),
                  labelText: 'Título, autor ou ISBN',
                  counterText: '',
                ),
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => search(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: search, child: const Text('Buscar')),
          ],
        ),
        const SizedBox(height: 12),
        _Categories(
          selected: library.searchCategory,
          change: (category) {
            library.searchCategory = category;
            search();
          },
        ),
        if (library.selected == null)
          const _Notice(message: 'Crie um acervo para adicionar exemplares.'),
        if (library.catalog?.items.isEmpty ?? false)
          const _Notice(
            message:
                'Nenhuma edição encontrada. Tente outro termo ou categoria.',
          ),
        if (isbn != null &&
            isbnCandidate(_query.text) == isbn &&
            library.catalog?.items.isEmpty == true &&
            !library.isLoadingCatalog &&
            library.catalogError == null)
          OutlinedButton(
            onPressed: _externalBusy
                ? null
                : () => _lookupExternal(library, isbn),
            child: Text(
              _externalBusy
                  ? 'Consultando fontes externas…'
                  : 'Buscar ISBN nas fontes externas',
            ),
          ),
        for (final edition in library.catalog?.items ?? const <Edition>[])
          _EditionTile(
            key: ValueKey(edition.id),
            edition: edition,
            cover: () => _cover(edition),
            correction: edition.isPrivate ? null : () => _correct(edition),
            open: () => context.push(
              Uri(
                path: '/leitura/capitulos',
                queryParameters: {
                  'obra': edition.workId,
                  'titulo': edition.title,
                },
              ).toString(),
            ),
            add: library.selected == null ? null : () => _register(edition),
            publication: edition.isPrivate
                ? () => _requestPublication(edition)
                : null,
          ),
        if (library.isLoadingCatalog) const LinearProgressIndicator(),
        if (library.catalogError case final message?)
          _Notice(message: message, retry: library.search)
        else if (library.catalog?.nextOffset != null &&
            !library.isLoadingCatalog)
          TextButton(
            onPressed: () => library.search(append: true),
            child: const Text('Carregar mais edições'),
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, this.action, required this.children});

  final String title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            ?action,
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}

class _Categories extends StatelessWidget {
  const _Categories({required this.selected, required this.change});

  final Category? selected;
  final ValueChanged<Category?> change;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: selected == null,
          onSelected: (_) => change(null),
        ),
        for (final category in Category.values)
          ChoiceChip(
            label: Text(category.plural),
            selected: selected == category,
            onSelected: (_) => change(category),
          ),
      ],
    ),
  );
}

class _CopyCard extends StatelessWidget {
  const _CopyCard({
    required this.copy,
    required this.onTap,
    required this.onCover,
  });

  final Copy copy;
  final VoidCallback onTap;
  final VoidCallback onCover;

  @override
  Widget build(BuildContext context) {
    final edition = copy.edition;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tooltip(
          message: 'Abrir ${edition.title}',
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: CoverThumbnail(
                  editionId: edition.id,
                  coverIsbn: edition.isPrivate && edition.externalCover
                      ? edition.isbn
                      : null,
                  title: edition.title,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                edition.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Opções de ${edition.title}',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: onTap,
                  child: const Text('Abrir exemplar'),
                ),
                PopupMenuItem(
                  value: onCover,
                  child: const Text('Capa privada'),
                ),
              ],
            ),
          ],
        ),
        Text(
          edition.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class _EditionTile extends StatelessWidget {
  const _EditionTile({
    super.key,
    required this.edition,
    this.open,
    this.add,
    this.publication,
    this.cover,
    this.correction,
  });

  final Edition edition;
  final VoidCallback? open;
  final VoidCallback? add;
  final VoidCallback? publication;
  final VoidCallback? cover;
  final VoidCallback? correction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadata = [
      edition.category.singular,
      if (edition.isPrivate) 'Privado',
      edition.label,
      ?edition.publisher,
      ?edition.isbn,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ListTile(
          onTap: add ?? open,
          title: Text(edition.title),
          subtitle: Text(metadata),
          trailing:
              add == null &&
                  publication == null &&
                  cover == null &&
                  correction == null
              ? null
              : Wrap(
                  children: [
                    if (cover != null ||
                        correction != null ||
                        publication != null)
                      PopupMenuButton<VoidCallback>(
                        tooltip: 'Opções de ${edition.title}',
                        onSelected: (action) => action(),
                        itemBuilder: (_) => [
                          if (open case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Ver capítulos'),
                            ),
                          if (cover case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Capa privada'),
                            ),
                          if (correction case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Sugerir correção'),
                            ),
                          if (publication case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Solicitar publicação'),
                            ),
                        ],
                      ),
                    if (add != null)
                      IconButton(
                        tooltip: 'Adicionar ${edition.title}',
                        icon: const Icon(Icons.add),
                        onPressed: add,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Tentar novamente')),
        ],
      ),
    ),
  );
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    this.subtitle,
    required this.label,
    this.initialValue = '',
    this.maximumLength,
    this.keyboard,
    required this.button,
    required this.validate,
    required this.submit,
  });

  final String title;
  final String? subtitle;
  final String label;
  final String initialValue;
  final int? maximumLength;
  final TextInputType? keyboard;
  final String button;
  final String? Function(String) validate;
  final Future<void> Function(String) submit;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _input = TextEditingController(
    text: widget.initialValue,
  );
  bool _saving = false;
  String? _error;
  String? _attemptedValue;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final value = _input.text.trim();
    setState(() {
      _saving = true;
      _error = null;
      _attemptedValue = value;
    });
    try {
      await widget.submit(value);
      if (mounted) Navigator.of(context).pop(true);
    } on LibraryFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageIntro(
              eyebrow: 'Organização da biblioteca',
              title: widget.title,
              description:
                  widget.subtitle ??
                  'Preencha os dados para atualizar sua coleção.',
              icon: Icons.library_books_outlined,
            ),
            if (widget.subtitle case final text?) ...[
              Text(text),
              const SizedBox(height: 12),
            ],
            TextFormField(
              autofocus: true,
              enabled: _attemptedValue == null,
              controller: _input,
              maxLength: widget.maximumLength,
              keyboardType: widget.keyboard,
              decoration: InputDecoration(
                labelText: widget.label,
                counterText: '',
              ),
              validator: (value) => widget.validate((value ?? '').trim()),
              onFieldSubmitted: (_) => _save(),
            ),
            if (_error case final message?) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(message)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Salvando…' : widget.button),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }
}
