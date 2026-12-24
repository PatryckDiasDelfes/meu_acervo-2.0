import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:meu_acervo/core/errors/library_failure.dart';

import '../../domain/account_repository.dart';

class AccountController extends ChangeNotifier {
  AccountController(this._repository);
  final AccountRepository _repository;
  bool _disposed = false;
  bool _busy = false;
  String? _message;
  AccountPreferences? _loaded;
  bool get busy => _busy;
  String? get message => _message;
  AccountPreferences? get loaded => _loaded;

  Future<void> load() => _run(() async {
    _loaded = await _repository.preferences();
  });

  Future<void> save(String name, bool automatic) => _run(() async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const LibraryFailure('Informe um nome para o Social.');
    }
    await _repository.save((name: trimmed, automatic: automatic));
    // Confirm the persisted value instead of treating the write response as
    // the source of truth. This also refreshes the form's canonical value.
    _loaded = await _repository.preferences();
    _message = 'Preferências salvas.';
  });

  Future<void> export(Future<void> Function(Uint8List) writeFile) =>
      _run(() async {
        final bytes = await _repository.exportArchive();
        if (_disposed) return;
        await writeFile(bytes);
        _message = 'Arquivo ZIP gerado.';
      });

  Future<void> delete(Future<void> Function() signOut) => _run(() async {
    await _repository.delete();
    await signOut();
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || _disposed) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await action();
    } on LibraryFailure catch (failure) {
      _message = failure.message;
    } catch (_) {
      _message = 'Não foi possível concluir. Tente novamente.';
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
