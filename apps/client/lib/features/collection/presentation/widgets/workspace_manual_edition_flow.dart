import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_page_controller.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/manual_edition_dialog.dart';

/// Owns manual/private bibliographic edition creation for workspace flows.
class WorkspaceManualEditionFlow {
  const WorkspaceManualEditionFlow._();

  static Future<Edition?> createManualEdition({
    required BuildContext context,
    required WorkspacePageController controller,
    ExternalEdition? suggestion,
    String? initialIsbn,
    String? initialTitle,
    String? initialAuthor,
  }) {
    final contributions = controller.contributions;
    return showDialog<Edition>(
      context: context,
      builder: (_) {
        final dialog = ManualEditionDialog(
          suggestion: suggestion,
          initialTitle: initialTitle,
          initialAuthor: initialAuthor,
          initialIsbn: initialIsbn ?? controller.isbnFromQuery,
          initialCategory: suggestion == null
              ? null
              : controller.library.searchCategory,
        );
        if (controller.store == null) return dialog;
        return Provider<ContributionsRepository>.value(
          value: contributions!,
          child: dialog,
        );
      },
    );
  }

  static Future<Edition?> resolveRegistrationEdition({
    required BuildContext context,
    required WorkspacePageController controller,
    required String isbn,
    required String title,
    required String author,
    required bool manual,
  }) async {
    ExternalEdition? suggestion;
    if (!manual) {
      suggestion = await controller.catalog.lookup(isbn);
      if (!context.mounted || suggestion == null) return null;
    }
    return createManualEdition(
      context: context,
      controller: controller,
      suggestion: suggestion,
      initialIsbn: isbn,
      initialTitle: title,
      initialAuthor: author,
    );
  }
}
