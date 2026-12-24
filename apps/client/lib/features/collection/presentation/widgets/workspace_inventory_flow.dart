import 'package:meu_acervo/features/guest_library/presentation/controllers/financial_report_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/pages/scan_page.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/account_inventory.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/registration_controller.dart';
import 'package:meu_acervo/features/guest_library/presentation/pages/organize_page.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/organizer.dart';
import 'package:meu_acervo/features/guest_library/presentation/widgets/organization_feedback.dart';

/// Presentation-level navigation flows for inventory and batch ISBN capture.
class WorkspaceInventoryFlow {
  const WorkspaceInventoryFlow._();

  static Future<void> openInventory({
    required BuildContext context,
    required LibraryController library,
    required OfflineLibrary? store,
    required bool organize,
    required ValueChanged<bool> onBusyChanged,
  }) async {
    if (library.selected == null) return;
    onBusyChanged(true);
    final account = AccountInventory(
      store ?? context.read<AcervoApi>(),
      context.read<OrganizationRepository>(),
      library,
    );
    try {
      await account.load(organize);
      if (!context.mounted || account.selected.id != library.selected?.id) {
        return;
      }
      final result = await Navigator.push<OrganizationResult>(
        context,
        MaterialPageRoute(
          builder: (_) => organize
              ? OrganizePage(account)
              : SummaryPage(
                  FinancialReportController(
                    account.copies,
                    collections: account.collections,
                    selected: account.selected.id,
                    load: account.copiesFor,
                  ),
                ),
        ),
      );
      if (!context.mounted) return;
      Future<void> refresh() async {
        if (organize) store?.sync();
        await library.loadCopies();
      }

      if (result != null) {
        showOrganizationUndo(context, result, refresh: refresh);
      }
      await refresh();
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (context.mounted) onBusyChanged(false);
    }
  }

  static Future<void> scanBatch({
    required BuildContext context,
    required LibraryController library,
    required OfflineLibrary? store,
    required ValueChanged<bool> onBusyChanged,
    required Future<void> Function(Edition) register,
    required Future<void> Function({
      ExternalEdition? suggestion,
      String? initialIsbn,
    })
    addManual,
  }) async {
    final target = library.selected;
    if (target == null) return;
    final api = context.read<AcervoApi>();
    final codes = await scanBooks(context, batch: true);
    if (!context.mounted || codes == null) return;
    onBusyChanged(true);
    try {
      final registration = RegistrationController(library, target);
      await for (final (:isbn, :edition, :suggestion) in registration.batch(
        codes,
        lookup: (isbn) => lookupExternalEdition(api, isbn),
      )) {
        if (!context.mounted || !registration.active) return;
        if (edition != null) {
          await register(edition);
        } else {
          await addManual(suggestion: suggestion, initialIsbn: isbn);
        }
      }
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (context.mounted) onBusyChanged(false);
    }
  }
}
