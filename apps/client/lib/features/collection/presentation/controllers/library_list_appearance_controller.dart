import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:meu_acervo/features/reading/data/book_reading_profile_store.dart';

import '../../data/local/list_appearance_preferences.dart';
import '../../domain/library_list_appearance.dart';

class LibraryListAppearanceController extends ChangeNotifier {
  LibraryListAppearanceController(this.scope, String collection)
    : _preferences = ListAppearancePreferences(scope, collection);

  final String scope;
  final ListAppearancePreferences _preferences;
  late final _reading = BookReadingProfileStore();
  StreamSubscription<String>? _changes;
  Map<String, BookReadingState> _profiles = {};
  LibraryListAppearance appearance = const LibraryListAppearance();
  bool ready = false;
  bool _disposed = false;
  int _loadVersion = 0;

  Future<void> start() async {
    try {
      appearance = await _preferences.read();
    } catch (_) {
      // O acervo segue disponível com a aparência padrão.
    }
    if (_disposed) return;
    ready = true;
    notifyListeners();
    _changes = BookReadingProfileStore.changes.listen((key) {
      if (key.startsWith(scope)) unawaited(_refreshProfiles());
    });
    await _refreshProfiles();
  }

  Future<void> save(LibraryListAppearance value) async {
    await _preferences.write(value);
    if (_disposed) return;
    appearance = value;
    notifyListeners();
    await _refreshProfiles();
  }

  Future<void> _refreshProfiles() async {
    final version = ++_loadVersion;
    if (!appearance.showsReading) {
      _profiles = {};
      return;
    }
    try {
      final profiles = await _reading.readScope(scope);
      if (_disposed || version != _loadVersion) return;
      _profiles = profiles;
      notifyListeners();
    } catch (_) {
      // A falha na leitura de perfis não impede a navegação pelo acervo.
    }
  }

  String caption({
    required String? readingId,
    String? author,
    String? shelf,
    required int copies,
  }) {
    final profile = _profiles[readingId];
    return appearance.caption(
      author: author,
      shelf: shelf,
      copies: copies,
      readingStatus: profile?.status.label,
      rating: profile?.rating ?? 0,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_changes?.cancel());
    super.dispose();
  }
}
