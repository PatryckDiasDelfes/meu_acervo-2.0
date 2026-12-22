import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_profile_store.dart';

/// Coordena persistência e estado operacional independente da interface do leitor.
///
/// A página continua responsável por diálogos, navegação e integração com a
/// engine visual. Este controller centraliza preferências, perfis, posições,
/// locais de leitura e sincronização remota, mantendo o Hive como fonte local.
class EpubReaderController {
  EpubReaderController({
    required this.book,
    required this.library,
    this.positionSync,
  });

  final Map<String, dynamic> book;
  final Box<dynamic> library;
  final EpubPositionSync? positionSync;

  EpubReaderPreferences preferences = const EpubReaderPreferences();

  /// Engine EPUB e fonte binária pertencem ao controller, não à página.
  late final EpubController engine = EpubController();
  late final FlutterTts audio = FlutterTts();

  /// Mantém o EPUB importado como um único documento binário durante a sessão.
  late final Uint8List documentBytes = _asBytes(book['bytes'] as List);
  // Imported and migrated EPUBs already carry a verified SHA-256. Reuse it
  // instead of hashing up to 25 MiB synchronously during the reader's build.
  late final String contentHash =
      (book['sha256'] as String?)?.trim().isNotEmpty == true
      ? (book['sha256'] as String).trim()
      : sha256.convert(documentBytes).toString();
  late final EpubSource source = EpubSource.fromData(documentBytes);

  Map<String, dynamic> get _storedBook {
    final stored = library.get(book['id']);
    return stored is Map ? Map<String, dynamic>.from(stored) : book;
  }

  /// O CFI só é válido enquanto os bytes do EPUB permanecerem iguais.
  String? get resumableCfi {
    final stored = _storedBook;
    final cfi = stored['cfi'];
    final savedHash = stored['positionContentHash'] ?? stored['sha256'];
    if (cfi is! String || cfi.isEmpty) return null;
    if (savedHash is String && savedHash != contentHash) return null;
    return cfi;
  }

  /// Location maps are generated from a particular EPUB rendition and must not
  /// be reused after the imported file changes.
  String? get cachedLocations {
    final stored = _storedBook;
    final locationsHash = stored['locationsContentHash'] ?? stored['sha256'];
    if (locationsHash != contentHash) return null;
    final value = stored['locations'];
    if (value is String && value.isNotEmpty) return value;
    if (value is List) {
      final entries = value.whereType<String>().toList();
      return entries.isEmpty ? null : jsonEncode(entries);
    }
    return null;
  }

  static Uint8List _asBytes(List bytes) =>
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes.cast<int>());

  static const String accountSettingsKey = '__reader_account_defaults';
  static const String profilesKey = '__reader_named_profiles';
  static const EpubReaderProfileStore _profileStore = EpubReaderProfileStore();

  Timer? _positionUpload;
  Timer? _positionSave;
  Map<String, dynamic>? _pendingPosition;
  bool _disposed = false;

  String get _settingsKey => 'epub_reader_settings_${book['id']}';

  Future<EpubReaderPreferences> loadPreferences() async {
    final storage = await SharedPreferences.getInstance();
    final accountDefaults = library.get(accountSettingsKey);
    final raw =
        storage.getString(_settingsKey) ??
        (accountDefaults is String ? accountDefaults : null);
    if (raw == null) return preferences;
    try {
      preferences = EpubReaderPreferences.decode(raw);
    } catch (_) {
      // Configurações inválidas/legadas não impedem a abertura do livro.
    }
    return preferences;
  }

  Future<void> persistPreferences(EpubReaderPreferences value) async {
    preferences = value;
    final storage = await SharedPreferences.getInstance();
    await storage.setString(_settingsKey, value.encode());
  }

  Future<void> saveAccountDefaults(EpubReaderPreferences value) => library.put(
    accountSettingsKey,
    const EpubReaderPreferences().withReadingAppearance(value).encode(),
  );

  EpubReaderPreferences? loadAccountDefaults() {
    final raw = library.get(accountSettingsKey);
    if (raw is! String) return null;
    return EpubReaderPreferences.decode(raw);
  }

  Map<String, String> readProfiles() =>
      _profileStore.decode(library.get(profilesKey));

  Future<void> writeProfiles(Map<String, String> profiles) =>
      library.put(profilesKey, _profileStore.encode(profiles));

  Future<void> saveProfile(
    String name,
    EpubReaderPreferences preferences,
  ) async {
    final profiles = _profileStore.save(
      readProfiles(),
      name,
      const EpubReaderPreferences().withReadingAppearance(preferences),
    );
    await writeProfiles(profiles);
  }

  Future<void> renameProfile(String oldName, String newName) =>
      writeProfiles(_profileStore.rename(readProfiles(), oldName, newName));

  Future<void> deleteProfile(String name) =>
      writeProfiles(_profileStore.delete(readProfiles(), name));

  /// Resolve the opening CFI before the WebView emits its first relocation.
  Future<void> prepareInitialPosition({
    Future<bool> Function(Map<String, dynamic>)? acceptRemote,
  }) async {
    try {
      await reconcilePosition(
        timeout: const Duration(seconds: 3),
        acceptRemote: acceptRemote,
      );
    } catch (_) {
      // Opening offline or after a timeout keeps the saved local position.
    }
  }

  bool _keepLocalOnFirstRelocation = false;

  Future<Map<String, dynamic>?> reconcilePosition({
    Duration? timeout,
    Future<bool> Function(Map<String, dynamic>)? acceptRemote,
  }) async {
    final sync = positionSync;
    if (sync == null ||
        !library.isOpen ||
        _disposed ||
        _pendingPosition != null) {
      return null;
    }

    final before = library.get(book['id']);
    if (before is! Map) return null;
    final storedOriginal = Map<String, dynamic>.from(before);
    final original = Map<String, dynamic>.from(storedOriginal);
    final savedContentHash =
        original['positionContentHash'] ?? original['sha256'];
    final stalePosition =
        savedContentHash is String && savedContentHash != contentHash;
    if (stalePosition) {
      // Never upload a CFI from a previous edition under the current hash.
      original
        ..remove('cfi')
        ..remove('positionChangedAt')
        ..remove('positionContentHash')
        ..['progress'] = 0.0;
    }
    final request = sync.reconcile(original);
    final resolved = await (timeout == null
        ? request
        : request.timeout(timeout));

    if (acceptRemote != null &&
        resolved['cfi'] is String &&
        resolved['cfi'] != original['cfi'] &&
        !_disposed &&
        !await acceptRemote(resolved)) {
      _keepLocalOnFirstRelocation = true;
      return null;
    }

    if (_disposed || !library.isOpen || _pendingPosition != null) return null;
    final latest = library.get(book['id']);
    if (latest is! Map) return null;

    // A local page change wins if it happened while the cloud request was
    // running; never replace a newer in-session position with a stale result.
    if (latest['cfi'] != storedOriginal['cfi'] ||
        latest['positionChangedAt'] != storedOriginal['positionChangedAt']) {
      return null;
    }

    final merged = {
      ...Map<String, dynamic>.from(latest),
      'cfi': resolved['cfi'],
      'progress': resolved['progress'],
      'positionChangedAt': resolved['positionChangedAt'],
      'positionContentHash': contentHash,
    };
    await library.put(book['id'], merged);
    return merged;
  }

  Future<void> saveLocations(String locations) async {
    if (locations.isEmpty || !library.isOpen) return;
    final id = book['id'];
    final current = library.get(id);
    if (current is! Map) return;
    await library.put(id, {
      ...Map<String, dynamic>.from(current),
      'locations': locations,
      'locationsContentHash': contentHash,
    });
  }

  Future<void> savePosition(EpubLocation location) async {
    if (_keepLocalOnFirstRelocation) {
      // The engine may normalize the opening CFI even before the user turns a page.
      _keepLocalOnFirstRelocation = false;
      return;
    }
    if (!library.isOpen || !location.progress.isFinite || _disposed) return;
    final current = library.get(book['id']);
    if (current is! Map) return;
    final pending = _pendingPosition;
    final pendingCfi = pending?['cfi'] ?? current['cfi'];
    final pendingHash =
        pending?['positionContentHash'] ?? current['positionContentHash'];
    if (pendingCfi == location.startCfi && pendingHash == contentHash) return;

    _pendingPosition = {
      'cfi': location.startCfi,
      'progress': location.progress.clamp(0.0, 1.0),
      'positionChangedAt': DateTime.now().toUtc().toIso8601String(),
      'positionContentHash': contentHash,
    };
    _positionSave?.cancel();
    _positionSave = Timer(
      const Duration(milliseconds: 700),
      _persistPendingPosition,
    );
  }

  int _positionWriteFailures = 0;
  Future<void>? _positionWrite;
  Object? _positionPersistenceError;

  bool get hasPendingPosition => _pendingPosition != null;
  Object? get positionPersistenceError => _positionPersistenceError;

  Future<void> _persistPendingPosition() {
    _positionSave?.cancel();
    _positionSave = null;
    final running = _positionWrite;
    if (running != null) return running;

    final pending = _pendingPosition;
    if (pending == null || !library.isOpen) return Future<void>.value();
    final current = library.get(book['id']);
    if (current is! Map) return Future<void>.value();

    late final Future<void> operation;
    operation =
        _writePendingPosition(
          pending,
          Map<String, dynamic>.from(current),
        ).whenComplete(() {
          if (identical(_positionWrite, operation)) _positionWrite = null;
        });
    _positionWrite = operation;
    return operation;
  }

  Future<void> _writePendingPosition(
    Map<String, dynamic> pending,
    Map<String, dynamic> current,
  ) async {
    try {
      await library.put(book['id'], {...current, ...pending});
      _positionPersistenceError = null;
      _positionWriteFailures = 0;
      if (identical(_pendingPosition, pending)) _pendingPosition = null;
    } catch (error) {
      // Keep the newest in-memory position until Hive confirms the write.
      _positionPersistenceError = error;
      _positionWriteFailures++;
      if (!_disposed && library.isOpen) {
        final exponent = (_positionWriteFailures - 1).clamp(0, 6);
        final delay = Duration(milliseconds: 500 * (1 << exponent));
        _positionSave = Timer(delay, () {
          unawaited(_persistPendingPosition());
        });
      }
      return;
    }

    // A newer page event may arrive while the previous write is in flight.
    if (_pendingPosition != null) {
      if (!_disposed) {
        _positionSave?.cancel();
        _positionSave = Timer(const Duration(milliseconds: 100), () {
          unawaited(_persistPendingPosition());
        });
      }
      return;
    }
    if (positionSync != null) {
      _positionUpload?.cancel();
      _positionUpload = Timer(const Duration(seconds: 2), flushPosition);
    }
  }

  Future<void> flushPosition() async {
    _positionUpload?.cancel();
    _positionSave?.cancel();
    await _persistPendingPosition();
    _positionUpload?.cancel();
    _positionUpload = null;
    // Never upload an older position while a newer local write is pending.
    if (_pendingPosition != null ||
        _positionWrite != null ||
        positionSync == null ||
        !library.isOpen) {
      return;
    }
    final savedBook = library.get(book['id']);
    if (savedBook is! Map) return;
    try {
      await positionSync!.upload(savedBook);
    } catch (_) {
      // O timestamp local permite tentar novamente na próxima abertura.
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _positionUpload?.cancel();
    _positionSave?.cancel();
    _positionUpload = null;
    await flushPosition();
  }
}
