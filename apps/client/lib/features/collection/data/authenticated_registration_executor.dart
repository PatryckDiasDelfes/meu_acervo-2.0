import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_coordinator.dart';

/// Contract for executing an authenticated registration through the existing
/// online API or the owner's durable offline command queue.
abstract interface class AuthenticatedRegistrationExecutor {
  Future<AuthenticatedRegistrationResult> execute(
    AuthenticatedRegistrationPlan plan,
  );
}
