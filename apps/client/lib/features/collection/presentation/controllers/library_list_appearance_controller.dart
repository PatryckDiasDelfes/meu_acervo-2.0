import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:meu_acervo/features/reading/data/book_reading_profile_store.dart';

import '../../data/local/list_appearance_preferences.dart';
import '../../domain/library_list_appearance.dart';

class LibraryListAppearanceController extends ChangeNotifier {
  LibraryListAppearanceController(
    this.scope,
    String collection, {
    ListAppearancePreferences? preferences,
    BookReadingProfileStore? reading,
  }) : _preferences =
           preferences ?? ListAppearancePreferences(scope, collection),
       _readingStore = reading;

  final String scope;
  final ListAppearancePreferences _preferences;
  final BookReadingProfileStore? _readingStore;
  late final _reading = _readingStore ?? BookReadingProfileStore();
  StreamSubscription<String>? _changes;
  Map<String, BookReadingState>? _profiles;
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
    if (!value.showsReading) _profiles = null;
    notifyListeners();
    unawaited(_refreshProfiles());
  }

  Future<void> _refreshProfiles() async {
    final version = ++_loadVersion;
    if (!appearance.showsReading) return;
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
    required Iterable<String?> shelves,
    required int copies,
  }) {
    final profiles = _profiles;
    final profile = profiles?[readingId];
    final status = profile?.status ?? BookReadingStatus.unread;
    return appearance.caption(
      author: author,
      shelves: shelves,
      copies: copies,
      readingStatus: profiles == null ? null : status.label,
      rating: profiles == null
          ? null
          : status == BookReadingStatus.finished
          ? profile?.rating ?? 0
          : 0,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_changes?.cancel());
    super.dispose();
  }
}
