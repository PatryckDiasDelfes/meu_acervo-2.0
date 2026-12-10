import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_access_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_transfer_page.dart';
import 'package:meu_acervo/features/account/presentation/pages/account_page.dart';
import 'package:meu_acervo/features/auth/presentation/pages/recovery_page.dart';
import 'package:meu_acervo/features/auth/presentation/pages/sign_in_page.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/pages/workspace_page.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';
import 'package:meu_acervo/features/loans/presentation/pages/loans_page.dart';
import 'package:meu_acervo/features/mascots/presentation/pages/mascot_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_admin_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_page.dart';
import 'package:meu_acervo/features/reading/presentation/pages/reading_page.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/social/presentation/pages/social_page.dart';
import 'package:meu_acervo/features/profile/presentation/pages/profile_page.dart';
import 'package:meu_acervo/features/settings/presentation/pages/settings_page.dart';
import 'package:meu_acervo/shared/widgets/acervo_navigation.dart';

GoRouter createAppRouter({
  required SessionController session,
  required AcervoApi api,
  required GuestLibrary guestLibrary,
  required AcervoApi Function(String accountId) transferApi,
}) => GoRouter(
  initialLocation: '/',
  refreshListenable: session,
  redirect: (_, state) {
    final authenticated = session.session != null;
    final onSignIn = state.matchedLocation == '/entrar';
    final recovering = state.matchedLocation == '/recuperar-senha';
    if (authenticated && session.recovering) {
      return recovering ? null : '/recuperar-senha';
    }
    if (recovering) return authenticated ? '/' : '/entrar';
    if (!authenticated &&
        !const {
          '/',
          '/acervo',
          '/leitura',
          '/perfil',
          '/configuracoes',
          '/acervo-local',
          '/entrar',
        }.contains(state.matchedLocation)) {
      final destination = Uri.encodeComponent(state.uri.toString());
      return '/entrar?redirect=$destination';
    }
    if (authenticated && onSignIn) {
      final requested = state.uri.queryParameters['redirect'];
      if (requested != null) {
        final destination = Uri.tryParse(requested);
        final path = destination?.path ?? '';
        if (destination != null &&
            destination.hasScheme == false &&
            destination.hasAuthority == false &&
            path.startsWith('/') &&
            path != '/entrar' &&
            path != '/recuperar-senha') {
          return destination.toString();
        }
      }
      return '/';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/acervo-local', redirect: (_, _) => '/acervo'),
    GoRoute(
      path: '/incorporar-acervo',
      builder: (_, _) {
        final user = session.session!.user;
        return GuestTransferPage(
          key: ValueKey(user.id),
          library: guestLibrary,
          account: user.email ?? user.id,
          api: transferApi(user.id),
        );
      },
    ),
    GoRoute(
      path: '/admin/premium',
      redirect: (_, _) => session.isPremiumAdmin ? null : '/',
      builder: (_, _) => PremiumAdminPage(api: api),
    ),
    GoRoute(path: '/recuperar-senha', builder: (_, _) => const RecoveryPage()),
    GoRoute(path: '/conta', builder: (_, _) => const AccountPage()),

    GoRoute(path: '/epubs', redirect: (_, _) => '/leitura'),
    GoRoute(
      path: '/leitura/capitulos',
      builder: (_, state) => ReadingPage(
        key: ValueKey(state.uri.queryParameters['obra']),
        initialWork: state.uri.queryParameters['obra'],
        initialTitle: state.uri.queryParameters['titulo'],
      ),
    ),
    GoRoute(
      path: '/paginometro',
      builder: (_, _) => const ReadingPage(meterOnly: true),
    ),
    GoRoute(path: '/emprestimos', builder: (_, _) => const LoansPage()),
    GoRoute(path: '/mascote', builder: (_, _) => const MascotPage()),
    GoRoute(
      path: '/solicitacoes',
      builder: (_, _) => ContributionsPage(api: api),
    ),
    GoRoute(path: '/social', builder: (_, _) => const SocialPage()),

    GoRoute(
      path: '/premium',
      builder: (_, _) => PremiumPage(api: api),
    ),

    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        final accountId = context.watch<SessionController>().session?.user.id;
        return AcervoNavigation(
          key: ValueKey(accountId),
          location: state.uri.path,
          child: navigationShell,
        );
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/acervo',
              builder: (context, _) =>
                  context.watch<SessionController>().session == null
                  ? GuestLibraryPage(
                      library: guestLibrary,
                      onSignIn: () => context.push('/entrar'),
                    )
                  : MultiProvider(
                      providers: [
                        ChangeNotifierProvider(
                          create: (_) {
                            final controller = LibraryController(
                              RestLibraryRepository(api),
                            );
                            unawaited(controller.initialize());
                            return controller;
                          },
                        ),
                        ChangeNotifierProvider(
                          create: (_) =>
                              CoverPreviewsController(RestCoverRepository(api)),
                        ),
                      ],
                      child: const WorkspacePage(),
                    ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/leitura',
              redirect: (_, state) =>
                  state.uri.queryParameters.containsKey('obra')
                  ? state.uri.replace(path: '/leitura/capitulos').toString()
                  : null,
              builder: (context, _) {
                final accountId = context
                    .watch<SessionController>()
                    .session
                    ?.user
                    .id;
                if (accountId == null) {
                  return const EpubLibraryPage(
                    key: ValueKey('guest'),
                    accountId: 'guest',
                    offlineMode: true,
                  );
                }
                return EpubLibraryPage(
                  key: ValueKey(accountId),
                  accountId: accountId,
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, _) =>
                  context.watch<SessionController>().session == null
                  ? GuestHomePage(
                      onOpenLibrary: () => context.go('/acervo'),
                      onSignIn: () => context.push('/entrar'),
                    )
                  : const SocialPage(home: true),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/perfil',
              builder: (context, _) =>
                  context.watch<SessionController>().session == null
                  ? GuestAccessPage(
                      title: 'Perfil',
                      description: 'Crie sua identidade literária, destaque livros da sua coleção e acompanhe suas atividades.',
                      onSignIn: () => context.push('/entrar'),
                    )
                  : const ProfilePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/configuracoes',
              builder: (context, _) =>
                  context.watch<SessionController>().session == null
                  ? const SettingsPage(offlineMode: true)
                  : const SettingsPage(),
            ),
          ],
        ),
      ],
    ),

    GoRoute(path: '/entrar', builder: (_, _) => const SignInPage()),
  ],
);

GoRouter createOfflineRouter(GuestLibrary library) => GoRouter(
  initialLocation: '/',
  redirect: (_, state) =>
      const {
        '/',
        '/acervo',
        '/leitura',
        '/perfil',
        '/configuracoes',
      }.contains(state.matchedLocation)
      ? null
      : '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AcervoNavigation(location: state.uri.path, child: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/acervo',
              builder: (_, _) => GuestLibraryPage(library: library),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/leitura',
              builder: (_, _) => const EpubLibraryPage(
                key: ValueKey('guest'),
                accountId: 'guest',
                offlineMode: true,
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, _) => GuestHomePage(
                onOpenLibrary: () => context.go('/acervo'),
                notice: 'Modo local: seus exemplares ficam neste dispositivo. A configuração da API e do Supabase habilita os recursos conectados.',
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/perfil',
              builder: (_, _) => const GuestAccessPage(
                title: 'Perfil',
                description: 'O perfil e a identidade literária estarão disponíveis quando a conta estiver configurada.',
                onSignIn: null,
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/configuracoes',
              builder: (_, _) => const SettingsPage(offlineMode: true),
            ),
          ],
        ),
      ],
    ),
  ],
);
import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/epub/data/epub_import.dart';
import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_statistics_page.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_reader_page.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_book_cover.dart';

/// Biblioteca local de arquivos EPUB.
///
/// Os bytes e a posição de leitura ficam no armazenamento local do aplicativo.
/// No navegador, o Hive CE usa IndexedDB; nos dispositivos, usa armazenamento
/// persistente do aplicativo.
class EpubLibraryPage extends StatefulWidget {
  const EpubLibraryPage({
    super.key,
    required this.accountId,
    this.offlineMode = false,
  });

  final String accountId;
  final bool offlineMode;

  @override
  State<EpubLibraryPage> createState() => _EpubLibraryPageState();
}

class _EpubLibraryPageState extends State<EpubLibraryPage> {
  static const _layoutKey = '__layout';
  late final Future<Box<dynamic>> _boxFuture = _openLibrary();
  _ReadingStatus? _filter;

  Future<Box<dynamic>> _openLibrary() async {
    final box = await Hive.openBox<dynamic>('epub_library_${widget.accountId}');
    unawaited(_loadOlderBookCovers(box));
    return box;
  }

  Future<void> _loadOlderBookCovers(Box<dynamic> box) async {
    for (final key in box.keys.toList()) {
      if (!mounted || !box.isOpen) return;
      final book = box.get(key);
      if (book is! Map ||
          book['metadataLoaded'] == true ||
          book['bytes'] is! List) {
        continue;
      }

      EpubDetails? details;
      try {
        details = await compute(
          inspectEpubBook,
          _bookBytes(book['bytes'] as List),
        );
      } on FormatException {
        // Keep the original record when an older EPUB cannot be inspected.
      } catch (_) {
        continue;
      }
      if (!mounted || !box.isOpen) return;
      final current = box.get(key);
      if (current is! Map) continue;
      try {
        await box.put(key, {
          ...current,
          'title': ?details?.title,
          'cover': ?details?.cover,
          'metadataLoaded': true,
        });
      } catch (_) {
        continue;
      }
      if (mounted) setState(() {});
    }
  }

  bool _importing = false;
  String? _error;

  Future<void> _importBook() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Livro EPUB', extensions: ['epub']),
        ],
      );
      if (file == null) return;

      final name = file.name.trim();
      if (!name.toLowerCase().endsWith('.epub')) {
        throw const FormatException('Selecione um arquivo .epub.');
      }
      if (await file.length() > epubImportLimit) {
        throw const FormatException('Selecione um EPUB de até 25 MiB.');
      }
      final content = BytesBuilder(copy: false);
      await for (final chunk in file.openRead()) {
        if (content.length + chunk.length > epubImportLimit) {
          throw const FormatException('Selecione um EPUB de até 25 MiB.');
        }
        content.add(chunk);
      }
      final bytes = content.takeBytes();
      final details = await compute(inspectEpubBook, bytes);

      final box = await _boxFuture;
      if (!mounted) return;
      final existing = findImportedEpub(box.values, bytes, details.hash);
      if (existing != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Este EPUB já está na biblioteca.'),
            action: SnackBarAction(
              label: 'Abrir',
              onPressed: () {
                if (mounted) _openBook(box, existing);
              },
            ),
          ),
        );
        return;
      }

      final id = const Uuid().v4();
      await box.put(id, <String, dynamic>{
        'id': id,
        'name': name,
        'bytes': bytes,
        'sha256': details.hash,
        'metadataLoaded': true,
        'title': details.title,
        'cover': details.cover,
        'cfi': null,
        'progress': 0.0,
        'addedAt': DateTime.now().toIso8601String(),
      });
      if (mounted) setState(() {});
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível salvar o EPUB neste dispositivo.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _removeBook(Box<dynamic> box, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover livro?'),
        content: const Text('O arquivo EPUB será removido deste dispositivo.'),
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
    if (confirmed != true) return;
    await box.delete(id);
    if (mounted) setState(() {});
  }

  bool _openingBook = false;

  Future<void> _openBook(Box<dynamic> box, Map<String, dynamic> book) async {
    if (_openingBook) return;
    _openingBook = true;
    try {
      final id = book['id'] as String;
      final saved = box.get(id);
      if (saved is! Map) return;
      var current = Map<String, dynamic>.from(saved);
      EpubPositionSync? sync;
      try {
        final client = Supabase.instance.client;
        if (client.auth.currentUser?.id == widget.accountId) {
          final hash =
              (current['sha256'] as String?) ??
              await compute<Uint8List, String>(
                _epubHash,
                _bookBytes(current['bytes'] as List),
              );
          sync = EpubPositionSync(client, widget.accountId, hash);
          final position = await sync.reconcile(current);
          if (!mounted || !box.isOpen) return;
          final latest = box.get(id);
          if (latest is! Map) return;
          current = {
            ...Map<String, dynamic>.from(latest),
            'sha256': hash,
            'cfi': position['cfi'],
            'progress': position['progress'],
            'positionChangedAt': position['positionChangedAt'],
          };
          await box.put(id, current);
        }
      } catch (_) {
        // The local copy remains readable without a connection or session.
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              EpubReaderPage(book: current, box: box, positionSync: sync),
        ),
      );
    } finally {
      _openingBook = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _bookAction(
    Box<dynamic> box,
    Map<String, dynamic> book,
    bool remove,
  ) async {
    final id = book['id'] as String;
    if (remove) return _removeBook(box, id);
    final current = box.get(id);
    if (current is! Map) return;
    await box.put(id, {
      ...current,
      'finished': _status(current) != _ReadingStatus.finished,
    });
    if (mounted) setState(() {});
  }

  Widget _bookTile(Box<dynamic> box, Map<String, dynamic> book, bool grid) {
    final title = _title(book);
    final status = _status(book);
    final progress = status == _ReadingStatus.finished ? 1.0 : _progress(book);
    final menu = PopupMenuButton<bool>(
      tooltip: 'Opções de $title',
      onSelected: (remove) => _bookAction(box, book, remove),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: false,
          child: Text(
            status == _ReadingStatus.finished
                ? 'Desmarcar como lido'
                : 'Marcar como lido',
          ),
        ),
        const PopupMenuItem(value: true, child: Text('Remover')),
      ],
    );
    final description = '${status.label} · ${(progress * 100).round()}%';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: grid
          ? InkWell(
              onTap: () => _openBook(box, book),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        EpubBookCover(bytes: book['cover'] as Uint8List?),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: Material(
                            color: Theme.of(context).colorScheme.surface,
                            shape: const CircleBorder(),
                            child: menu,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    value: progress,
                    semanticsLabel: description,
                  ),
                ],
              ),
            )
          : ListTile(
              leading: SizedBox(
                width: 40,
                height: 56,
                child: EpubBookCover(bytes: book['cover'] as Uint8List?),
              ),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(description),
              onTap: () => _openBook(box, book),
              trailing: menu,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leitura')),
      body: FutureBuilder<Box<dynamic>>(
        future: _boxFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Não foi possível abrir a biblioteca neste dispositivo.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final box = snapshot.data!;
          final grid = box.get(_layoutKey) != 'list';
          final books =
              box.values
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .where((book) => _filter == null || _status(book) == _filter)
                  .toList()
                ..sort(
                  (a, b) => (b['addedAt'] as String? ?? '').compareTo(
                    a['addedAt'] as String? ?? '',
                  ),
                );

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PageIntro(
                        eyebrow: 'Biblioteca digital',
                        title: 'Continue de onde parou',
                        description: 'Seus arquivos EPUB, progresso e preferências de leitura reunidos em um só lugar.',
                        icon: Icons.auto_stories_outlined,
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton.icon(
                            onPressed: _importing ? null : _importBook,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Importar EPUB'),
                          ),
                          if (!widget.offlineMode)
                            OutlinedButton.icon(
                              onPressed: () => context.push('/paginometro'),
                              icon: const Icon(Icons.speed_outlined),
                              label: const Text('Paginômetro'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    EpubLibraryStatisticsPage(library: box),
                              ),
                            ),
                            icon: const Icon(Icons.insights_outlined),
                            label: const Text('Estatísticas'),
                          ),
                          if (!widget.offlineMode)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/leitura/capitulos'),
                              icon: const Icon(Icons.format_list_numbered),
                              label: const Text('Capítulos e volumes'),
                            ),
                        ],
                      ),
                      if (_importing) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(
                          semanticsLabel: 'Importando EPUB',
                        ),
                      ],
                      if (_error case final error?) ...[
                        const SizedBox(height: 8),
                        Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        selected: {grid},
                        segments: const [
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.grid_view),
                            label: Text('Grade'),
                          ),
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.view_list),
                            label: Text('Lista'),
                          ),
                        ],
                        onSelectionChanged: (selection) async {
                          await box.put(
                            _layoutKey,
                            selection.single ? 'grid' : 'list',
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final status in [null, ..._ReadingStatus.values])
                            ChoiceChip(
                              label: Text(status?.filterLabel ?? 'Todos'),
                              selected: _filter == status,
                              onSelected: (_) =>
                                  setState(() => _filter = status),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: books.isEmpty
                    ? SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            _filter == null
                                ? 'Importe um EPUB para começar sua biblioteca digital.'
                                : 'Nenhum livro neste filtro.',
                          ),
                        ),
                      )
                    : grid
                    ? SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 180,
                              mainAxisExtent: 208,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], true),
                      )
                    : SliverList.builder(
                        itemCount: books.length,
                        itemBuilder: (_, index) =>
                            _bookTile(box, books[index], false),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _ReadingStatus {
  unread('A ler', 'A ler'),
  reading('Lendo', 'Lendo'),
  finished('Lido', 'Lidos');

  const _ReadingStatus(this.label, this.filterLabel);
  final String label;
  final String filterLabel;
}

double _progress(Map book) =>
    ((book['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);

_ReadingStatus _status(Map book) {
  final progress = _progress(book);
  if (book['finished'] == true || (book['finished'] == null && progress == 1)) {
    return _ReadingStatus.finished;
  }
  if (progress > 0 || (book['cfi'] as String?)?.isNotEmpty == true) {
    return _ReadingStatus.reading;
  }
  return _ReadingStatus.unread;
}

String _title(Map<String, dynamic> book) =>
    (book['title'] ?? book['name'] ?? 'Livro sem título') as String;

Uint8List _bookBytes(List bytes) =>
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

String _epubHash(Uint8List bytes) => sha256.convert(bytes).toString();
