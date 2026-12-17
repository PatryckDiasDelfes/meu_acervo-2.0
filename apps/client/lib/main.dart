import 'dart:async';
import 'dart:developer' as developer;

import 'package:meu_acervo/features/collection/data/background.dart';
import 'package:meu_acervo/core/router/app_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

import 'package:meu_acervo/core/config/app_config.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/contributions/data/datasources/contributions_remote_datasource.dart';
import 'package:meu_acervo/features/contributions/data/repositories/rest_contributions_repository.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/loans/data/datasources/organization_remote_datasource.dart';
import 'package:meu_acervo/features/loans/data/repositories/rest_organization_repository.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:meu_acervo/features/reading/data/datasources/reading_remote_datasource.dart';
import 'package:meu_acervo/features/reading/data/repositories/rest_reading_repository.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/social/data/datasources/social_remote_datasource.dart';
import 'package:meu_acervo/features/social/data/repositories/rest_social_repository.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';

Future<void> main() async {
  final startupTrace = developer.TimelineTask()..start('app.bootstrap');
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  if (!AppConfig.isConfigured) {
    runApp(SetupRequiredApp(appearance: await ThemeController.load()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      startupTrace.finish();
    });
    return;
  }

  final appearance = await ThemeController.load();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
  runApp(
    MeuAcervoApp(
      auth: Supabase.instance.client.auth,
      apiUrl: AppConfig.apiBaseUrl,
      appearance: appearance,
    ),
  );

  // O registro do worker não é requisito para o primeiro frame.
  // O app permanece utilizável enquanto o Android prepara a sincronização.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    startupTrace.finish();
    unawaited(startSyncWorker());
  });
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

  late final _router = createAppRouter(
    session: _session,
    api: _api,
    guestLibrary: _guestLibrary,
    transferApi: (accountId) =>
        AcervoApi(widget.apiUrl.replaceFirst(RegExp(r'/$'), ''), _http, () {
          final current = _session.session;
          return current?.user.id == accountId ? current?.accessToken : null;
        }),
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
          themeMode: ThemeMode.light,
          themeAnimationDuration: const Duration(milliseconds: 240),
          themeAnimationCurve: Curves.easeInOutCubic,
          theme: AppTheme.forAppearance(widget.appearance.selected),
          darkTheme: AppTheme.forAppearance(widget.appearance.selected),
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
  const SetupRequiredApp({super.key, required this.appearance});

  final ThemeController appearance;

  @override
  State<SetupRequiredApp> createState() => _SetupRequiredAppState();
}

class _SetupRequiredAppState extends State<SetupRequiredApp> {
  late final _router = createOfflineRouter(GuestLibrary.local());

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<ThemeController>.value(
        value: widget.appearance,
        child: ListenableBuilder(
          listenable: widget.appearance,
          builder: (context, _) => MaterialApp.router(
            title: 'Meu Acervo',
            debugShowCheckedModeBanner: false,
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            themeMode: ThemeMode.light,
            themeAnimationDuration: const Duration(milliseconds: 240),
            themeAnimationCurve: Curves.easeInOutCubic,
            theme: AppTheme.forAppearance(widget.appearance.selected),
            darkTheme: AppTheme.forAppearance(widget.appearance.selected),
            routerConfig: _router,
          ),
        ),
      );

  @override
  void dispose() {
    _router.dispose();
    widget.appearance.dispose();
    super.dispose();
  }
}
