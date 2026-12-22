import 'dart:typed_data';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:uuid/uuid.dart';

typedef RegisterAuthenticatedCopies = Future<List<String>> Function(
  AuthenticatedRegistrationPlan plan,
);

typedef SaveAuthenticatedCopyInventory =
    Future<AuthenticatedInventoryReceipt> Function({
      required String collectionId,
      required String copyId,
      required String operationId,
      required String condition,
      required AuthenticatedRegistrationPlan plan,
    });

typedef SaveAuthenticatedEditionCover = Future<void> Function(
  String editionId,
  Uint8List bytes,
);

/// Which durable step failed while applying a registration plan.
enum AuthenticatedRegistrationStage { register, inventory, cover }

/// Describes durable progress so the caller can safely resume with the same
/// plan and operation identity instead of creating a second registration.
class AuthenticatedRegistrationFailure implements Exception {
  const AuthenticatedRegistrationFailure({
    required this.stage,
    required this.registrationId,
    required this.copyIds,
    required this.completedInventoryCopyIds,
    required this.cause,
  });

  final AuthenticatedRegistrationStage stage;
  final String registrationId;
  final List<String> copyIds;
  final List<String> completedInventoryCopyIds;
  final Object cause;

  @override
  String toString() =>
      'Authenticated registration failed at $stage '
      '(registration: $registrationId, copies: ${copyIds.length}, '
      'inventory completed: ${completedInventoryCopyIds.length}): $cause';
}

/// Confirms whether legacy free-text inventory history was durably stored.
/// A gateway must not silently discard non-empty history.
class AuthenticatedInventoryReceipt {
  const AuthenticatedInventoryReceipt({required this.historyPersisted});

  final bool historyPersisted;
}

class AuthenticatedRegistrationResult {
  const AuthenticatedRegistrationResult({
    required this.registrationId,
    required this.copyIds,
    required this.inventoryCopyIds,
    required this.coverSaved,
    this.queued = false,
  });

  final String registrationId;
  final List<String> copyIds;
  final List<String> inventoryCopyIds;
  final bool coverSaved;

  /// True when OfflineLibrary durably accepted the workflow for later replay.
  final bool queued;
}

/// Coordinates the authenticated multi-record workflow.
///
/// The server's registration endpoint creates all physical copies atomically.
/// Inventory is a separate idempotent operation per copy, and a private cover
/// is stored once per edition. The coordinator never pretends these separate
/// operations form one database transaction: failures report exactly which
/// durable steps completed, and every retry reuses deterministic operation IDs.
class AuthenticatedRegistrationCoordinator {
  const AuthenticatedRegistrationCoordinator({
    required this.registerCopies,
    required this.saveInventory,
    required this.saveCover,
  });

  final RegisterAuthenticatedCopies registerCopies;
  final SaveAuthenticatedCopyInventory saveInventory;
  final SaveAuthenticatedEditionCover saveCover;

  Future<AuthenticatedRegistrationResult> execute(
    AuthenticatedRegistrationPlan plan,
  ) async {
    if (plan.requiresBibliographicReview) {
      throw const LibraryFailure(
        'Revise os dados bibliográficos antes de cadastrar esta edição.',
      );
    }

    final List<String> copyIds;
    if (plan.isEditing) {
      copyIds = [plan.copyMetadata.copyId!];
    } else {
      try {
        copyIds = await registerCopies(plan);
      } catch (error) {
        throw AuthenticatedRegistrationFailure(
          stage: AuthenticatedRegistrationStage.register,
          registrationId: plan.registrationId,
          copyIds: const [],
          completedInventoryCopyIds: const [],
          cause: error,
        );
      }
      if (copyIds.length != plan.quantity ||
          copyIds.any((id) => id.trim().isEmpty) ||
          copyIds.toSet().length != copyIds.length) {
        throw AuthenticatedRegistrationFailure(
          stage: AuthenticatedRegistrationStage.register,
          registrationId: plan.registrationId,
          copyIds: List.unmodifiable(copyIds),
          completedInventoryCopyIds: const [],
          cause: const LibraryFailure(
            'A API retornou uma lista de exemplares inconsistente.',
          ),
        );
      }
    }

    final completed = <String>[];
    for (final copyId in copyIds) {
      final operationId = _inventoryOperationId(plan.registrationId, copyId);
      try {
        final receipt = await saveInventory(
          collectionId: plan.collectionId,
          copyId: copyId,
          operationId: operationId,
          condition: plan.copyMetadata.condition,
          plan: plan,
        );
        if (plan.copyMetadata.inventory.history.isNotEmpty &&
            !receipt.historyPersisted) {
          throw const LibraryFailure(
            'O histórico textual do inventário não foi confirmado pela persistência.',
          );
        }
        completed.add(copyId);
      } catch (error) {
        throw AuthenticatedRegistrationFailure(
          stage: AuthenticatedRegistrationStage.inventory,
          registrationId: plan.registrationId,
          copyIds: List.unmodifiable(copyIds),
          completedInventoryCopyIds: List.unmodifiable(completed),
          cause: error,
        );
      }
    }

    final cover = plan.coverBytes;
    if (cover != null && cover.isNotEmpty) {
      try {
        await saveCover(plan.edition.id, cover);
      } catch (error) {
        throw AuthenticatedRegistrationFailure(
          stage: AuthenticatedRegistrationStage.cover,
          registrationId: plan.registrationId,
          copyIds: List.unmodifiable(copyIds),
          completedInventoryCopyIds: List.unmodifiable(completed),
          cause: error,
        );
      }
    }

    return AuthenticatedRegistrationResult(
      registrationId: plan.registrationId,
      copyIds: List.unmodifiable(copyIds),
      inventoryCopyIds: List.unmodifiable(completed),
      coverSaved: cover != null && cover.isNotEmpty,
    );
  }

  static String _inventoryOperationId(String registrationId, String copyId) =>
      const Uuid().v5(
        Namespace.url.value,
        'meu-acervo/registration/$registrationId/copy/$copyId/inventory',
      );
}
