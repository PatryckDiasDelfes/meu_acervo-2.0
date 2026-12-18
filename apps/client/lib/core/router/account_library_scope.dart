import 'dart:async';

import '../../features/collection/data/background.dart';
import '../../features/collection/data/offline_library.dart';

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

class AccountLibraryScope extends StatelessWidget {
  const AccountLibraryScope({required this.id, required this.api, super.key});
  final String id;
  final AcervoApi api;
  @override
  Widget build(BuildContext context) => MultiProvider(
    key: ValueKey(id),
    providers: [
      Provider<AcervoApi>.value(value: api),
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
      ChangeNotifierProvider(
        create: (scope) {
          final controller = LibraryController(
            RestLibraryRepository(scope.read<OfflineLibrary>()),
            accountId: id,
          );
          unawaited(controller.initialize());
          return controller;
        },
      ),
      Provider<LibraryDisplayController>(
        create: (_) => LibraryDisplayController(DisplayPreferences(id)),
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
  );
}
Formatted 1 file (0 changed) in 0.00 seconds.
