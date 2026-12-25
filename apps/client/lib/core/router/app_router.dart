import 'package:meu_acervo/features/contributions/presentation/widgets/catalog_cover_requests.dart';

import 'route_access.dart';

import 'package:meu_acervo/features/reading/data/epub_history_store.dart';

import 'account_library_scope.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_access_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/collection/presentation/pages/guest_transfer_page.dart';
import 'package:meu_acervo/features/account/presentation/pages/account_page.dart';
import 'package:meu_acervo/features/auth/presentation/pages/recovery_page.dart';
import 'package:meu_acervo/features/auth/presentation/pages/sign_in_page.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';
import 'package:meu_acervo/features/loans/presentation/pages/loans_page.dart';
import 'package:meu_acervo/features/mascots/presentation/pages/mascot_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_admin_page.dart';
import 'package:meu_acervo/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_page.dart';
import 'package:meu_acervo/features/reading/presentation/pages/reading_page.dart';
import 'package:meu_acervo/features/epub/pages/epub_library_page.dart';
import 'package:meu_acervo/features/social/presentation/pages/social_page.dart';
import 'package:meu_acervo/features/profile/presentation/pages/profile_page.dart';
import 'package:meu_acervo/features/settings/presentation/pages/settings_page.dart';
import 'package:meu_acervo/features/settings/presentation/pages/storage_page.dart';
import 'package:meu_acervo/shared/widgets/acervo_navigation.dart';

GoRouter createAppRouter({
  required SessionController session,
  required AcervoApi api,
  required GuestLibrary guestLibrary,
  required AcervoApi Function(String accountId) transferApi,
}) => GoRouter(
  initialLocation: '/',
  refreshListenable: session,
  redirect: (_, state) => accessRedirect(
    authenticated: session.session != null,
    recoveryPending: session.recovering,
    matchedPath: state.matchedLocation,
    uri: state.uri,
  ),
  routes: [
    GoRoute(
      path: '/acervo-local',
      redirect: (_, _) => session.session == null ? '/acervo' : null,
      builder: (context, _) => GuestLibraryPage(
        library: guestLibrary,
        onSignIn: () => context.go('/acervo'),
        exitLabel: 'Voltar à conta',
      ),
    ),
    GoRoute(
      path: '/incorporar-acervo',
      builder: (_, _) {
        final user = session.session!.user;
        final accountApi = transferApi(user.id);
        return GuestTransferPage(
          key: ValueKey(user.id),
          library: guestLibrary,
          account: user.email ?? user.id,
          api: accountApi,
          repository: RestLibraryRepository(accountApi),
        );
      },
    ),
    GoRoute(
      path: '/admin/catalog',
      redirect: (_, _) => session.isAdmin ? null : '/',
      builder: (_, _) => AdminDashboardPage(api: api),
    ),
    GoRoute(
      path: '/admin/premium',
      redirect: (_, _) => session.isPremiumAdmin ? null : '/',
      builder: (_, _) => PremiumAdminPage(api: api),
    ),
    GoRoute(path: '/recuperar-senha', builder: (_, _) => const RecoveryPage()),
    GoRoute(
      path: '/conta',
      builder: (context, _) => AccountPage(
        key: ValueKey(
          context.select<SessionController, String?>((s) => s.session?.user.id),
        ),
      ),
    ),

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
      builder: (_, _) =>
          const ReadingPage(meterOnly: true, epubHistory: EpubHistoryStore()),
    ),
    GoRoute(path: '/emprestimos', builder: (_, _) => const LoansPage()),
    GoRoute(path: '/mascote', builder: (_, _) => const MascotPage()),
    GoRoute(
      path: '/solicitacoes',
      builder: (_, _) => ContributionsPage(api: api),
    ),
    GoRoute(
      path: '/revisar-capas',
      redirect: (_, _) => session.isCatalogModerator ? null : '/',
      builder: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Revisar capas')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [CatalogCoverRequests(api: api, moderating: true)],
            ),
          ),
        ),
      ),
    ),
    GoRoute(path: '/social', builder: (_, _) => const SocialPage()),

    GoRoute(
      path: '/premium',
      builder: (_, _) => PremiumPage(api: api),
    ),

    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        final accountId = context.select<SessionController, String?>(
          (s) => s.session?.user.id,
        );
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

              builder: (context, _) {
                final id = context.select<SessionController, String?>(
                  (s) => s.session?.user.id,
                );
                if (id == null) {
                  return GuestLibraryPage(
                    library: guestLibrary,
                    onSignIn: () => context.go('/entrar', extra: '/acervo'),
                  );
                }
                return AccountLibraryScope(id: id, api: transferApi(id));
              },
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
              builder: (context, state) {
                final userId = context.select<SessionController, String?>(
                  (s) => s.session?.user.id,
                );
                final accountId = userId ?? 'offline-epub-preview';
                return EpubLibraryPage(
                  key: ValueKey(accountId),
                  accountId: accountId,
                  offlineMode: userId == null,
                  resumeId: state.uri.queryParameters['retomar'],
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, _) {
                final account = context.select<SessionController, String?>(
                  (session) => session.session?.user.id,
                );
                return GuestHomePage(
                  onOpenLibrary: () => context.go('/acervo'),
                  onOpenEpub: () => context.go('/leitura'),
                  epubAccountId: account ?? 'offline-epub-preview',
                  onResumeEpub: (id) => context.go(
                    Uri(
                      path: '/leitura',
                      queryParameters: {'retomar': id},
                    ).toString(),
                  ),
                  onOpenCommunity: () => context.push('/social'),
                  onSignIn: account == null
                      ? () => context.go('/entrar')
                      : null,
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/perfil',
              builder: (context, _) =>
                  context.select<SessionController, bool>(
                    (s) => s.session == null,
                  )
                  ? GuestAccessPage(
                      title: 'Perfil',
                      description: 'Crie sua identidade literária, destaque livros da sua coleção e acompanhe suas atividades.',
                      onSignIn: () => context.go('/entrar', extra: '/perfil'),
                    )
                  : ProfilePage(
                      key: ValueKey(
                        context.select<SessionController, String?>(
                          (s) => s.session?.user.id,
                        ),
                      ),
                    ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/configuracoes',
              builder: (context, _) =>
                  context.select<SessionController, bool>(
                    (s) => s.session == null,
                  )
                  ? const SettingsPage(offlineMode: true)
                  : const SettingsPage(),
              routes: [
                GoRoute(
                  path: 'armazenamento',
                  builder: (context, _) {
                    final accountId = context
                        .select<SessionController, String?>(
                          (s) => s.session?.user.id,
                        );
                    final scope = accountId ?? 'offline-epub-preview';
                    return StoragePage(key: ValueKey(scope), accountId: scope);
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    ),

    // Sign-in must be a matched location so session refresh can redirect it.
    GoRoute(
      path: '/entrar',
      builder: (context, state) => PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || session.session != null) return;
          context.go(switch (state.extra) {
            '/acervo' => '/acervo',
            '/perfil' => '/perfil',
            _ => '/',
          });
        },
        child: const SignInPage(),
      ),
    ),
  ],
);

GoRouter createOfflineRouter(GuestLibrary library, {String? notice}) =>
    GoRouter(
      initialLocation: '/',
      redirect: (_, state) => offlineRedirect(state.matchedLocation),
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) => AcervoNavigation(
            location: state.uri.path,
            child: navigationShell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/acervo',
                  builder: (context, _) => GuestLibraryPage(
                    library: library,
                    onSignIn: () => context.go('/entrar'),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/leitura',
                  builder: (_, state) => EpubLibraryPage(
                    key: const ValueKey('offline-epub-preview'),
                    resumeId: state.uri.queryParameters['retomar'],
                    accountId: 'offline-epub-preview',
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
                    onOpenEpub: () => context.go('/leitura'),
                    epubAccountId: 'offline-epub-preview',
                    onResumeEpub: (id) => context.go(
                      Uri(
                        path: '/leitura',
                        queryParameters: {'retomar': id},
                      ).toString(),
                    ),
                    onSignIn: () => context.go('/entrar'),
                    notice: notice ?? 'Modo local: seus exemplares ficam neste dispositivo. A configuração da API e do Supabase habilita os recursos conectados.',
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/perfil',
                  builder: (context, _) => GuestAccessPage(
                    title: 'Perfil',
                    description: 'O perfil e a identidade literária estarão disponíveis quando a conta estiver configurada.',
                    onSignIn: () => context.go('/entrar'),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/configuracoes',
                  builder: (_, _) => const SettingsPage(offlineMode: true),
                  routes: [
                    GoRoute(
                      path: 'armazenamento',
                      builder: (_, _) =>
                          const StoragePage(accountId: 'offline-epub-preview'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
      routes: [
        GoRoute(
          path: '/entrar',
          builder: (context, _) => GuestAccessPage(
            title: 'Entrar',
            description: 'A autenticação será liberada quando os serviços conectados estiverem configurados para este ambiente.',
            notice: notice ?? 'Configure SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY e API_BASE_URL para habilitar o login. Seu acervo local permanece disponível.',
            onSignIn: null,
          ),
        ),
      ],
    );
