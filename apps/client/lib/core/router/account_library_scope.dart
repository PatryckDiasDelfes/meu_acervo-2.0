import 'dart:async';

import '../../features/collection/data/background.dart';
import '../../features/collection/data/offline_library.dart';
import '../../features/collection/data/datasources/workspace_catalog_data_source.dart';
import '../../features/collection/domain/workspace_catalog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/collection/data/local/display_preferences.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/pages/workspace_page.dart';
import 'package:meu_acervo/features/contributions/data/datasources/contributions_remote_datasource.dart';
import 'package:meu_acervo/features/contributions/data/repositories/rest_contributions_repository.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/loans/data/datasources/organization_remote_datasource.dart';
import 'package:meu_acervo/features/loans/data/repositories/rest_organization_repository.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

class AccountLibraryScope extends StatelessWidget {
  const AccountLibraryScope({required this.id, required this.api, super.key});
  final String id;
  final AcervoApi api;
  @override
  Widget build(BuildContext context) => MultiProvider(
    key: ValueKey(id),
    providers: [
      Provider<AcervoApi>.value(value: api),
      Provider<WorkspaceCatalog>(
        create: (_) => WorkspaceCatalogDataSource(api),
      ),
      ChangeNotifierProvider(
        create: (context) {
          return OfflineLibrary(
            api,
            id,
            browseByTitle: true,
            schedule: scheduleUpload,
            cancel: cancelUpload,
          );
        },
      ),
      Provider<ContributionsRepository>(
        create: (scope) => RestContributionsRepository(
          ContributionsRemoteDataSource(scope.read<OfflineLibrary>()),
        ),
      ),
      Provider<OrganizationRepository>(
        create: (scope) => RestOrganizationRepository(
          OrganizationRemoteDataSource(scope.read<OfflineLibrary>()),
        ),
      ),
      Provider<LibraryDisplayController>(
        create: (_) => LibraryDisplayController(DisplayPreferences(id)),
      ),
      ChangeNotifierProvider(
        create: (scope) {
          final controller = LibraryController(
            RestLibraryRepository(scope.read<OfflineLibrary>()),
            accountId: id,
            display: scope.read<LibraryDisplayController>(),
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
              pendingCopyCover: library.pendingCopyCover,
              pendingCopyCoverRemoval: library.pendingCopyCoverRemoval,
              storeCover: library.storeCover,
            ),
          );
        },
      ),
    ],
    child: const WorkspacePage(),
  );
}
