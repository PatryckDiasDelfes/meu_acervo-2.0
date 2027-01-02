import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/core/config/app_config.dart';

class SessionController extends ChangeNotifier {
  SessionController(this._auth) {
    var previousUser = _auth.currentSession?.user;
    _subscription = _auth.onAuthStateChange.listen((state) {
      final user = state.session?.user;
      final unchangedUser = user == previousUser;
      previousUser = user;
      // API requests read the live token. Its rotation alone does not change UI.
      if (state.event == AuthChangeEvent.tokenRefreshed && unchangedUser)
        return;
      if (state.event == AuthChangeEvent.passwordRecovery) recovering = true;
      if (state.event == AuthChangeEvent.signedOut) recovering = false;
      notifyListeners();
    }, onError: (Object _) {});
  }

  final GoTrueClient _auth;
  late final StreamSubscription<AuthState> _subscription;

  bool recovering = false;

  Future<void> sendPasswordReset(String email) {
    const redirect = AppConfig.authRecoveryRedirect;
    return _auth.resetPasswordForEmail(
      email,
      redirectTo: redirect.isEmpty
          ? (kIsWeb ? Uri.base.origin : 'app.meuacervo://auth/recovery')
          : redirect,
    );
  }

  Future<void> finishPasswordReset(String password) async {
    await _auth.updateUser(UserAttributes(password: password));
    recovering = false;
    notifyListeners();
  }

  String get profileBio =>
      switch (session?.user.userMetadata?['meu_acervo_bio']) {
        final String bio => bio,
        _ => '',
      };

  Future<void> saveProfileBio(String owner, String bio) async {
    if (session?.user.id != owner || bio.length > 280) {
      throw StateError('Perfil ou bio inválida.');
    }
    await _auth.updateUser(UserAttributes(data: {'meu_acervo_bio': bio}));
  }

  Session? get session => _auth.currentSession;
  bool get isPremiumAdmin =>
      session?.user.appMetadata['meu_acervo_premium_admin'] == true;
  bool get isAdmin => session?.user.appMetadata['meu_acervo_admin'] == true;
  bool get isCatalogModerator =>
      session?.user.appMetadata['meu_acervo_catalog_moderator'] == true;
  bool get isSocialModerator =>
      session?.user.appMetadata['meu_acervo_social_moderator'] == true;

  Future<void> refreshSession() async {
    await _auth.refreshSession();
    notifyListeners();
  }

  String? get account => session?.user.email;

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithPassword(email: email, password: password);
  }

  /// Starts Google OAuth through Supabase Auth.
  ///
  /// The Supabase Google provider and redirect allow-list must be configured
  /// before this action can complete successfully in a deployed environment.
  Future<bool> signInWithGoogle() {
    final redirect = kIsWeb ? Uri.base.origin : AppConfig.authGoogleRedirect;
    return _auth.signInWithOAuth(OAuthProvider.google, redirectTo: redirect);
  }

  Future<bool> signUp(String email, String password) async {
    final response = await _auth.signUp(email: email, password: password);
    return response.session != null;
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
