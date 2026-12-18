import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'session_controller.dart';

class AuthFormController extends ChangeNotifier {
  AuthFormController(this._session);
  final SessionController _session;
  bool _disposed = false;
  bool _busy = false;
  bool _creating = false;
  String? _message;
  bool get busy => _busy;
  bool get creating => _creating;
  String? get message => _message;

  void toggleMode() {
    if (_busy) return;
    _creating = !_creating;
    _message = null;
    notifyListeners();
  }

  Future<void> submit(String email, String password) => _run(
    () async {
      if (_creating) {
        if (!await _session.signUp(email.trim(), password)) {
          _creating = false;
          _message = 'Confirme seu e-mail antes de entrar.';
        }
      } else {
        await _session.signIn(email.trim(), password);
      }
    },
    onAuthError: (error) => switch (error.code) {
      'invalid_credentials' => 'E-mail ou senha inválidos.',
      'email_not_confirmed' => 'Confirme seu e-mail antes de entrar.',
      'user_already_exists' => 'Já existe uma conta com este e-mail.',
      'weak_password' => 'Use uma senha mais forte.',
      _ => 'Não foi possível acessar sua conta. Tente novamente.',
    },
  );

  Future<void> google() => _run(
    () async {
      if (!await _session.signInWithGoogle()) _message = _googleFailed;
    },
    fallback: _googleFailed,
    onAuthError: (_) =>
        'Login Google indisponível. Verifique a configuração OAuth do projeto.',
  );

  static const _googleFailed =
      'Não foi possível iniciar o acesso com Google. Tente novamente.';

  Future<void> recover(String raw) => _run(() async {
    final email = raw.trim();
    if (!email.contains('@')) {
      _message = 'Informe seu e-mail para recuperar a senha.';
      return;
    }
    await _session.sendPasswordReset(email);
    _message = 'Se houver uma conta para este e-mail, você receberá um link.';
  }, fallback: 'Não foi possível solicitar o link. Tente novamente.');

  Future<void> reset(String password) => _run(
    () async {
      if (password.length < 8) {
        _message = 'Use pelo menos 8 caracteres.';
        return;
      }
      await _session.finishPasswordReset(password);
    },
    fallback:
        'Não foi possível salvar. Confira a senha ou solicite outro link.',
  );

  Future<void> _run(
    Future<void> Function() action, {
    String fallback = 'Não foi possível conectar. Tente novamente.',
    String Function(AuthException)? onAuthError,
  }) async {
    if (_busy || _disposed) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await action();
    } on AuthException catch (error) {
      _message = onAuthError?.call(error) ?? fallback;
    } catch (_) {
      _message = fallback;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
