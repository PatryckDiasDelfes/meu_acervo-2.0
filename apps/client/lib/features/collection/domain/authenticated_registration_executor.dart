import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_coordinator.dart';

/// Application boundary used by presentation controllers. Implementations
/// own the online/offline persistence details.
abstract interface class AuthenticatedRegistrationExecutor {
  Future<AuthenticatedRegistrationResult> execute(
    AuthenticatedRegistrationPlan plan,
  );
}
