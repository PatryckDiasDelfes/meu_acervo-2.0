import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/features/collection/data/datasources/inventory_record_data_source.dart';
import 'package:meu_acervo/features/collection/presentation/pages/inventory_record_page.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/authenticated_book_registration_controller.dart';
import 'package:meu_acervo/features/collection/presentation/pages/edition_details_page.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/copy_actions_dialog.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

import 'package:meu_acervo/features/collection/presentation/widgets/authenticated_registration_form_dialog.dart';

/// Dialog and navigation flows associated with a selected edition/copy.
class WorkspaceEditionFlow {
  const WorkspaceEditionFlow._();

  static Future<void> registerAuthenticatedEdition({
    required BuildContext context,
    required Edition edition,
    required LibraryController library,
    required AuthenticatedBookRegistrationController registration,
    required Future<Edition?> Function(
      String isbn, {
      required String title,
      required String author,
      required bool manual,
    })
    resolveEdition,
    required Future<Uint8List?> Function(Edition) loadCover,
    required bool catalogDialogOpen,
  }) async {
    try {
      final saved = await Navigator.of(context)
          .push<AuthenticatedRegistrationDialogResult>(
            MaterialPageRoute(
              builder: (_) => AuthenticatedRegistrationFormDialog(
                edition: edition,
                library: library,
                registration: registration,
                resolveEdition: resolveEdition,
                loadCover: loadCover,
              ),
            ),
          );
      if (!context.mounted || saved == null) return;
      if (catalogDialogOpen) Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved.queued
                ? 'Cadastro salvo neste dispositivo e aguardando sincronização.'
                : 'Cadastro concluído. Confira o acervo de destino.',
          ),
        ),
      );
    } on LibraryFailure catch (failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível preparar o cadastro.'),
          ),
        );
      }
    }
  }

  static Future<void> openDetails({
    required BuildContext context,
    required LibraryController library,
    required Edition edition,
    required OfflineLibrary? store,
    required Future<void> Function(Edition) register,
    required Future<void> Function(Edition) cover,
    required Future<void> Function(Edition) editMetadata,
    required Future<bool> Function(Copy, Map<String, dynamic>) editCopy,
  }) async {
    final acervo = library.selected;
    if (acervo == null) return;
    try {
      final copies = await library.editionCopies(acervo, edition);
      if (!context.mounted || acervo != library.selected) return;
      if (copies.isEmpty) {
        await store?.sync();
        if (context.mounted) await library.loadCopies();
        return;
      }
      final previews = context.read<CoverPreviewsController>();
      final choice = await Navigator.push<EditionChoice>(
        context,
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider.value(
            value: previews,
            child: EditionDetailsPage(copies, accountId: library.accountId),
          ),
        ),
      );
      if (!context.mounted || choice == null) return;
      switch (choice.action) {
        case EditionAction.archive:
          if (store == null) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Mover exemplar para a lixeira?'),
              content: Text(edition.title),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Voltar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Mover'),
                ),
              ],
            ),
          );
          if (!context.mounted || confirmed != true) return;
          await store.archive(choice.copy.id, true);
          await library.loadCopies();
        case EditionAction.add:
          await register(edition);
        case EditionAction.metadata:
          await editMetadata(edition);
        case EditionAction.cover:
          await cover(edition);
        case EditionAction.history:
          final record = InventoryRecord(
            store ?? context.read<AcervoApi>(),
            acervo.id,
            choice.copy.id,
          );
          final data = await record.load();
          if (context.mounted) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InventoryRecordPage(
                  record,
                  data,
                  onEdit: () => editCopy(choice.copy, data),
                ),
              ),
            );
          }
        case EditionAction.edit:
          await openCopy(
            context: context,
            library: library,
            store: store,
            copy: choice.copy,
          );
        case EditionAction.reading:
          final uri = Uri(
            path: '/leitura/capitulos',
            queryParameters: {'obra': edition.workId, 'titulo': edition.title},
          );
          if (context.mounted) context.push(uri.toString());
      }
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  static Future<void> openCopy({
    required BuildContext context,
    required LibraryController library,
    required OfflineLibrary? store,
    required Copy copy,
  }) async {
    final acervo = library.selected;
    if (acervo == null) return;
    final previews = context.read<CoverPreviewsController>();
    final destination = await showDialog<Acervo>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: previews,
        child: Provider<OrganizationRepository>.value(
          value: context.read<OrganizationRepository>(),
          child: CopyActionsDialog(
            acervo: acervo,
            copy: copy,
            destinations: library.acervos
                .where((item) => item.id != acervo.id)
                .toList(),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (destination != null) {
      try {
        await library.move(acervo, copy, destination);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Exemplar movido para ${destination.name}.'),
            ),
          );
        }
      } on LibraryFailure catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    }
    if (context.mounted) await library.loadCopies();
  }
}
