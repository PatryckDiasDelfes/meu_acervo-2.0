import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_transfer_page.dart';

import 'package:meu_acervo/core/config/app_config.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/account/presentation/pages/account_page.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/auth/presentation/pages/recovery_page.dart';
import 'package:meu_acervo/features/auth/presentation/pages/sign_in_page.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/pages/workspace_page.dart';
import 'package:meu_acervo/features/contributions/data/datasources/contributions_remote_datasource.dart';
import 'package:meu_acervo/features/contributions/data/repositories/rest_contributions_repository.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';
import 'package:meu_acervo/features/loans/data/datasources/organization_remote_datasource.dart';
import 'package:meu_acervo/features/loans/data/repositories/rest_organization_repository.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:meu_acervo/features/loans/presentation/pages/loans_page.dart';
import 'package:meu_acervo/features/mascots/presentation/pages/mascot_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_admin_page.dart';
import 'package:meu_acervo/features/premium/presentation/pages/premium_page.dart';
import 'package:meu_acervo/features/reading/data/datasources/reading_remote_datasource.dart';
import 'package:meu_acervo/features/reading/data/repositories/rest_reading_repository.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/presentation/pages/reading_page.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/social/data/datasources/social_remote_datasource.dart';
import 'package:meu_acervo/features/social/data/repositories/rest_social_repository.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/pages/social_page.dart';

import 'package:meu_acervo/features/profile/presentation/pages/profile_page.dart';
import 'package:meu_acervo/features/settings/presentation/pages/settings_page.dart';
import 'package:meu_acervo/shared/widgets/acervo_navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  if (!AppConfig.isConfigured) {
    runApp(const SetupRequiredApp());
    return;
  }

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
  runApp(
    MeuAcervoApp(
      auth: Supabase.instance.client.auth,
      apiUrl: AppConfig.apiBaseUrl,
      appearance: await ThemeController.load(),
    ),
  );
}

class MeuAcervoApp extends StatefulWidget {
  const MeuAcervoApp({
    super.key,
    required this.auth,
    required this.apiUrl,
    required this.appearance,
  });

  final GoTrueClient auth;
  final String apiUrl;
  final ThemeController appearance;

  @override
  State<MeuAcervoApp> createState() => _MeuAcervoAppState();
}

class _MeuAcervoAppState extends State<MeuAcervoApp> {
  late final _session = SessionController(widget.auth);
  final _http = http.Client();
  final _guestLibrary = GuestLibrary.local();

  late final AcervoApi _api = AcervoApi(
    widget.apiUrl.replaceFirst(RegExp(r'/$'), ''),
    _http,
    () => _session.session?.accessToken,
  );

  // Repositórios construídos uma vez e reutilizados nas rotas
  late final _readingRepository = RestReadingRepository(
    ReadingRemoteDataSource(_api),
  );
  late final _orgRepository = RestOrganizationRepository(
    OrganizationRemoteDataSource(_api),
  );
  late final _socialRepository = RestSocialRepository(
    SocialRemoteDataSource(_api),
  );

  late final _router = GoRouter(
    refreshListenable: _session,
    redirect: (_, state) {
      final authenticated = _session.session != null;
      final onSignIn = state.matchedLocation == '/entrar';
      final recovering = state.matchedLocation == '/recuperar-senha';
      if (authenticated && _session.recovering) {
        return recovering ? null : '/recuperar-senha';
      }
      if (recovering) return authenticated ? '/' : '/entrar';
      final onGuest = state.matchedLocation == '/acervo-local';
      if (!authenticated && !onSignIn && !onGuest) {
        return const {'/', '/acervo'}.contains(state.matchedLocation)
            ? '/acervo-local'
            : '/entrar';
      }
      if (authenticated && onSignIn) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/acervo-local',
        builder: (context, _) {
          final authenticated = _session.session != null;
          return GuestLibraryPage(
            library: _guestLibrary,
            onSignIn: () => context.go(authenticated ? '/acervo' : '/entrar'),
            exitLabel: authenticated ? 'Voltar à conta' : 'Entrar',
          );
        },
      ),
      GoRoute(
        path: '/incorporar-acervo',
        builder: (_, _) {
          final user = _session.session!.user;
          return GuestTransferPage(
            key: ValueKey(user.id),
            library: _guestLibrary,
            account: user.email ?? user.id,
            api: AcervoApi(
              widget.apiUrl.replaceFirst(RegExp(r'/$'), ''),
              _http,
              () {
                final current = _session.session;
                return current?.user.id == user.id
                    ? current?.accessToken
                    : null;
              },
            ),
          );
        },
      ),
      GoRoute(
        path: '/admin/premium',
        redirect: (_, _) => _session.isPremiumAdmin ? null : '/',
        builder: (_, _) => PremiumAdminPage(api: _api),
      ),
      GoRoute(
        path: '/recuperar-senha',
        builder: (_, _) => const RecoveryPage(),
      ),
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
        builder: (_, _) => ContributionsPage(api: _api),
      ),
      GoRoute(path: '/social', builder: (_, _) => const SocialPage()),

      GoRoute(
        path: '/premium',
        builder: (_, _) => PremiumPage(api: _api),
      ),

      StatefulShellRoute.indexedStack(
        builder: (_, state, navigationShell) => AcervoNavigation(
          key: ValueKey(_session.session?.user.id),
          location: state.uri.path,
          child: navigationShell,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/acervo',
                builder: (_, _) => MultiProvider(
                  providers: [
                    ChangeNotifierProvider(
                      create: (_) {
                        final controller = LibraryController(
                          RestLibraryRepository(_api),
                        );
                        unawaited(controller.initialize());
                        return controller;
                      },
                    ),
                    ChangeNotifierProvider(
                      create: (_) =>
                          CoverPreviewsController(RestCoverRepository(_api)),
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
                builder: (_, _) {
                  final accountId = _session.session!.user.id;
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
                builder: (_, _) => const SocialPage(home: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/perfil', builder: (_, _) => const ProfilePage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/configuracoes',
                builder: (_, _) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),

      GoRoute(path: '/entrar', builder: (_, _) => const SignInPage()),
    ],
  );

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _session,
    child: MultiProvider(
      providers: [
        Provider<AcervoApi>.value(value: _api),
        ChangeNotifierProvider<ThemeController>.value(value: widget.appearance),
        Provider<ReadingRepository>.value(value: _readingRepository),
        Provider<OrganizationRepository>.value(value: _orgRepository),
        Provider<SocialRepository>.value(value: _socialRepository),
        Provider<ContributionsRepository>(
          create: (_) =>
              RestContributionsRepository(ContributionsRemoteDataSource(_api)),
        ),
      ],
      child: ListenableBuilder(
        listenable: widget.appearance,
        builder: (context, _) => MaterialApp.router(
          title: 'Meu Acervo',
          debugShowCheckedModeBanner: false,
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          themeMode: widget.appearance.mode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          routerConfig: _router,
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    widget.appearance.dispose();
    _http.close();
    super.dispose();
  }
}

class SetupRequiredApp extends StatefulWidget {
  const SetupRequiredApp({super.key});

  @override
  State<SetupRequiredApp> createState() => _SetupRequiredAppState();
}

class _SetupRequiredAppState extends State<SetupRequiredApp> {
  final _library = GuestLibrary.local();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Meu Acervo',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: GuestLibraryPage(
      library: _library,
      notice:
          'Meu Acervo precisa da configuração da API e do Supabase '
          'para acessar uma conta. O acervo local está disponível.',
    ),
  );
}
