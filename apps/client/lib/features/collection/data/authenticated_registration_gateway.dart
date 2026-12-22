import 'dart:typed_data';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

import 'offline_library.dart';
import 'authenticated_registration_executor.dart';

import 'authenticated_book_registration_adapter.dart';
import 'authenticated_registration_coordinator.dart';

/// Connects the persistence-neutral registration plan to the existing API and
/// OfflineLibrary command queue. Android uses the encrypted vault; Web retains
/// the existing Hive persistence fallback. Commands are issued in coordinator
/// order: registration, each copy's inventory, then the edition cover.
class AuthenticatedRegistrationGateway
    implements AuthenticatedRegistrationExecutor {
  const AuthenticatedRegistrationGateway({
    required this.api,
    required this.covers,
  });

  final AcervoApi api;
  final CoverUploadRepository covers;

  @override
  Future<AuthenticatedRegistrationResult> execute(
    AuthenticatedRegistrationPlan plan,
  ) async {
    final coordinator = AuthenticatedRegistrationCoordinator(
      registerCopies: (registration) async {
        final response = await api.request(
          'collection/acervos/${registration.collectionId}/registrations/${registration.registrationId}',
          body: {
            'editionId': registration.edition.id,
            'quantity': registration.quantity,
            if (registration.shelfId != null)
              'initialShelf': registration.shelfId,
          },
        );
        if (response is! Map || response['copyIds'] is! List) {
          throw StateError('A API não retornou os IDs dos exemplares.');
        }
        final ids = (response['copyIds'] as List).whereType<String>().toList();
        if (ids.length != registration.quantity) {
          throw StateError(
            'A API retornou uma quantidade inconsistente de exemplares.',
          );
        }
        return ids;
      },
      saveInventory:
          ({
            required String collectionId,
            required String copyId,
            required String operationId,
            required String condition,
            required AuthenticatedRegistrationPlan plan,
          }) async {
            final inventory = plan.copyMetadata.inventory;
            await api.request(
              'collection/acervos/$collectionId/copies/$copyId/inventory/$operationId',
              body: {
                'series': inventory.series,
                'volume': inventory.volume,
                'total': inventory.total,
                'paid': inventory.paid,
                'value': inventory.value,
                'date': inventory.date,
                'source': inventory.source,
                'condition': condition,
                'history': inventory.history,
              },
            );
            // Online, the API committed the row. Offline, OfflineLibrary returns
            // only after the command and payload were durably queued locally.
            return const AuthenticatedInventoryReceipt(historyPersisted: true);
          },
      saveCover: (String editionId, Uint8List bytes) =>
          covers.save(editionId, bytes),
    );
    final offline = api;
    if (offline is OfflineLibrary) {
      final result = await offline.withQueuedCommands(
        () => coordinator.execute(plan),
      );
      return AuthenticatedRegistrationResult(
        registrationId: result.registrationId,
        copyIds: result.copyIds,
        inventoryCopyIds: result.inventoryCopyIds,
        coverSaved: result.coverSaved,
        queued: true,
      );
    }
    return coordinator.execute(plan);
  }
}
