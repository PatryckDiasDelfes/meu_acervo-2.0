import 'core/performance/frames.dart';

import 'dart:async';
import 'dart:developer' as developer;

import 'package:meu_acervo/features/collection/data/background.dart';
import 'package:meu_acervo/features/collection/data/datasources/workspace_catalog_data_source.dart';
import 'package:meu_acervo/features/collection/domain/workspace_catalog.dart';
import 'package:meu_acervo/core/router/app_router.dart';
import 'package:meu_acervo/core/storage/app_hive.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

import 'package:meu_acervo/core/config/app_config.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/admin/data/admin_repository.dart';
import 'package:meu_acervo/features/admin/domain/repositories/admin_repository.dart';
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

void main() {
  final startupTrace = developer.TimelineTask()..start('app.bootstrap');
  final clock = const bool.fromEnvironment('PROFILE_STARTUP')
      ? (Stopwatch()..start())
      : null;
  WidgetsFlutterBinding.ensureInitialized();
  monitorFrames();
  AppHive.enable();
  final appearance = ThemeController.start();
  if (!AppConfig.isConfigured) {
    runApp(SetupRequiredApp(appearance: appearance));
    unawaited(_afterFirstFrame(appearance, startupTrace, clock));
    return;
  }

  runApp(
    AppBootstrap(
      appearance: appearance,
      apiUrl: AppConfig.apiBaseUrl,
      supabaseUrl: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    ),
  );

  unawaited(_afterFirstFrame(appearance, startupTrace, clock));
}

Future<void> _afterFirstFrame(
  ThemeController appearance,
  developer.TimelineTask trace,
  Stopwatch? clock,
) async {
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  trace.finish();
  if (clock != null) {
    debugPrint('acervo_startup dart_raster_us=${clock.elapsedMicroseconds}');
  }
  AppHive.start();
  await appearance.restore();
}

class AppBootstrap extends StatefulWidget {
  const AppBootstrap({
    super.key,
    required this.appearance,
    required this.apiUrl,
    required this.supabaseUrl,
    required this.publishableKey,
  });

  final ThemeController appearance;
  final String apiUrl;
  final String supabaseUrl;
  final String publishableKey;

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  final _guestLibrary = GuestLibrary.local();
  bool _ready = false;
  bool _handedOff = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeAfterFirstFrame());
  }

  Future<void> _initializeAfterFirstFrame() async {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    if (mounted) await _initializeConnectedServices();
  }

  Future<void> _initializeConnectedServices() async {
    final trace = developer.TimelineTask()..start('app.connected_bootstrap');
    try {
      await Supabase.initialize(
        url: widget.supabaseUrl,
        publishableKey: widget.publishableKey,
      );
      if (!mounted) return;
      setState(() {
        _ready = true;
        _handedOff = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(startSyncWorker());
      });
    } catch (error, stackTrace) {
      developer.log(
        'Falha ao inicializar serviços conectados; mantendo o modo local.',
        name: 'app.bootstrap',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _notice = 'Os recursos conectados não iniciaram. Seu acervo local continua disponível neste dispositivo.';
      });
    } finally {
      trace.finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return MeuAcervoApp(
        auth: Supabase.instance.client.auth,
        guestLibrary: _guestLibrary,
        apiUrl: widget.apiUrl,
        appearance: widget.appearance,
      );
    }

    return SetupRequiredApp(
      key: ValueKey(_notice),
      guestLibrary: _guestLibrary,
      appearance: widget.appearance,
      disposeAppearance: false,
      notice: _notice ?? 'Seu acervo local já está disponível enquanto os recursos conectados iniciam.',
    );
  }

  @override
  void dispose() {
    if (!_handedOff) widget.appearance.dispose();
    super.dispose();
  }
}

class MeuAcervoApp extends StatefulWidget {
  const MeuAcervoApp({
    super.key,
    required this.auth,
    this.guestLibrary,
    required this.apiUrl,
    required this.appearance,
  });

  final GoTrueClient auth;
  final GuestLibrary? guestLibrary;
  final String apiUrl;
  final ThemeController appearance;

  @override
  State<MeuAcervoApp> createState() => _MeuAcervoAppState();
}

class _MeuAcervoAppState extends State<MeuAcervoApp> {
  late final _session = SessionController(widget.auth);
  final _http = http.Client();
  late final _guestLibrary = widget.guestLibrary ?? GuestLibrary.local();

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
        Provider<AdminRepository>(create: (_) => RestAdminRepository(_api)),
        Provider<WorkspaceCatalog>(
          create: (_) => WorkspaceCatalogDataSource(_api),
        ),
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
  const SetupRequiredApp({
    super.key,
    required this.appearance,
    this.disposeAppearance = true,
    this.guestLibrary,
    this.notice,
  });

  final ThemeController appearance;
  final bool disposeAppearance;
  final GuestLibrary? guestLibrary;
  final String? notice;

  @override
  State<SetupRequiredApp> createState() => _SetupRequiredAppState();
}

class _SetupRequiredAppState extends State<SetupRequiredApp> {
  late final _router = createOfflineRouter(
    widget.guestLibrary ?? GuestLibrary.local(),
    notice: widget.notice,
  );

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
            routerConfig: _router,
          ),
        ),
      );

  @override
  void dispose() {
    _router.dispose();
    if (widget.disposeAppearance) widget.appearance.dispose();
    super.dispose();
  }
}
