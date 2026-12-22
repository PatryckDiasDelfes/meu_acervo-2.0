import 'package:flutter/foundation.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_coordinator.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_executor.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

/// Coordinates a complete authenticated registration draft at the
/// presentation/application boundary. It deliberately does not construct a
/// partial draft from the simplified catalog dialog.
class AuthenticatedBookRegistrationController extends ChangeNotifier {
  AuthenticatedBookRegistrationController({
    required this.library,
    required this.executor,
    required this.loadShelves,
  });

  final LibraryController library;
  final AuthenticatedRegistrationExecutor executor;
  final Future<Map<String, String>> Function(String collectionId) loadShelves;

  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<AuthenticatedRegistrationResult> save({
    required BookRegistrationDraft draft,
    required Edition edition,
    required String registrationId,
  }) async {
    if (_disposed || library.isDisposed) {
      throw const LibraryFailure('O acervo não está mais disponível.');
    }
    if (busy) {
      throw const LibraryFailure('Já existe um cadastro em andamento.');
    }

    final target = library.acervos
        .where((acervo) => acervo.id == draft.destinationId)
        .firstOrNull;
    if (target == null) {
      throw const LibraryFailure(
        'O acervo de destino não está disponível nesta conta.',
      );
    }
    final refreshSelectedTarget = library.selected?.id == target.id;

    busy = true;
    error = null;
    _notify();

    try {
      final shelfOptions = draft.shelf.trim().isEmpty
          ? const <String, String>{}
          : await loadShelves(target.id);

      if (_disposed ||
          library.isDisposed ||
          !library.acervos.any((acervo) => acervo.id == target.id)) {
        throw const LibraryFailure(
          'O acervo de destino deixou de estar disponível durante o cadastro.',
        );
      }

      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: draft,
        edition: edition,
        shelfOptions: shelfOptions,
        registrationId: registrationId,
      );
      final result = await executor.execute(plan);

      // A queued result is already durable in OfflineLibrary. Do not replace
      // its local state with a remote-only refresh before replay completes.
      if (!result.queued &&
          !_disposed &&
          !library.isDisposed &&
          refreshSelectedTarget &&
          library.selected?.id == target.id) {
        await library.loadCopies(preserveVisible: true);
      }
      return result;
    } on LibraryFailure catch (failure) {
      error = failure.message;
      rethrow;
    } on AuthenticatedRegistrationFailure catch (failure) {
      error = 'Falha na etapa ${failure.stage}: ${failure.cause}';
      rethrow;
    } catch (_) {
      error = 'Não foi possível concluir o cadastro do exemplar.';
      rethrow;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
