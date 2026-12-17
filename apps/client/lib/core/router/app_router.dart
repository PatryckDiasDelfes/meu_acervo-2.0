import 'dart:async';

import '../../features/collection/data/background.dart';
import '../../features/collection/data/offline_library.dart';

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
              builder: (context, _) =>
                  context.select<SessionController, bool>(
                    (s) => s.session == null,
                  )
                  ? GuestLibraryPage(
                      library: guestLibrary,
                      onSignIn: () => context.go('/entrar', extra: '/acervo'),
                    )
                  : MultiProvider(
                      key: ValueKey(
                        context.read<SessionController>().session!.user.id,
                      ),
                      providers: [
                        ChangeNotifierProvider(
                          create: (context) {
                            final id = context
                                .read<SessionController>()
                                .session!
                                .user
                                .id;
                            return OfflineLibrary(
                              transferApi(id),
                              id,
                              browseByTitle: true,
                              schedule: scheduleUpload,
                              cancel: cancelUpload,
                            );
                          },
                        ),
                        ChangeNotifierProvider(
                          create: (scope) {
                            final id = context
                                .read<SessionController>()
                                .session!
                                .user
                                .id;
                            final controller = LibraryController(
                              RestLibraryRepository(
                                scope.read<OfflineLibrary>(),
                              ),
                              accountId: id,
                            );
                            unawaited(controller.initialize());
                            return controller;
                          },
                        ),
                        ChangeNotifierProvider(
                          create: (scope) {
                            final library = scope.read<OfflineLibrary>();
                            return CoverPreviewsController(
                              RestCoverRepository(
                                api,
                                readCover: library.readCover,
                                storeCover: library.storeCover,
                              ),
                            );
                          },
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
                final userId = context.select<SessionController, String?>(
                  (s) => s.session?.user.id,
                );
                final accountId = userId ?? 'offline-epub-preview';
                return EpubLibraryPage(
                  key: ValueKey(accountId),
                  accountId: accountId,
                  offlineMode: userId == null,
                );
              },
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              // A Home é a mesma experiência para visitante e conta.
              // A autenticação libera recursos conectados nas demais áreas,
              // mas não substitui a tela principal por outro produto visual.
              builder: (context, _) => GuestHomePage(
                onOpenLibrary: () => context.go('/acervo'),
                onOpenEpub: () => context.go('/leitura'),
                onSignIn:
                    context.select<SessionController, bool>(
                      (s) => s.session == null,
                    )
                    ? () => context.go('/entrar')
                    : null,
              ),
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
                  : const ProfilePage(),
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
          builder: (context, state, navigationShell) => AcervoNavigation(
            location: state.uri.path,
            child: navigationShell,
          ),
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
                    key: ValueKey('offline-epub-preview'),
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
                    notice: notice ?? 'Modo local: seus exemplares ficam neste dispositivo. A configuração da API e do Supabase habilita os recursos conectados.',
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
