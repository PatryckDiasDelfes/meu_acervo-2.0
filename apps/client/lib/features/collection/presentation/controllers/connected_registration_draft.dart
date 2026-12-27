import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../guest_library/data/guest_library.dart';
import 'connected_book_registration.dart';
import '../../../guest_library/presentation/controllers/book_list_controller.dart';

/// The operation and image are saved together before requesting any writes.
class ConnectedRegistrationDraft {
  const ConnectedRegistrationDraft(
    this.origin,
    this.operation,
    this.details, {
    this.editionId,
  });

  static const _key = 'connected-registration';
  final String origin, operation;
  final BookEdit details;
  final String? editionId;

  ConnectedBookRegistration registration(AcervoApi api, GuestLibrary store) =>
      ConnectedBookRegistration(
        api,
        details,
        operation,
        editionId: editionId,
        persistEdition: (id) => save(store, resolvedEdition: id),
      );

  static Future<ConnectedRegistrationDraft?> load(GuestLibrary store) async {
    final saved = await store.preference(_key);
    if (saved == null || saved.isEmpty) return null;
    final data = jsonDecode(saved) as Map<String, dynamic>;
    return ConnectedRegistrationDraft(
      data['origin'] as String,
      data['operation'] as String,
      (
        destination: data['destination'] as String,
        quantity: data['quantity'] as int,
        book: GuestCopy.fromJson(data['book'] as Map<String, dynamic>),
        cover: data['cover'] is String
            ? base64Decode(data['cover'] as String)
            : null,
      ),
      editionId: data['editionId'] as String?,
    );
  }

  static Future<ConnectedRegistrationDraft> prepare(
    GuestLibrary store,
    String origin,
    BookEdit details,
  ) async {
    var operation = const Uuid().v4();
    final legacy = await store.preference('connected-pending:$origin');
    if (legacy != null && legacy.isNotEmpty) {
      final saved = jsonDecode(legacy) as Map<String, dynamic>;
      final payload = jsonEncode([
        details.destination,
        details.quantity,
        details.book.toJson(),
      ]);
      if (saved['payload'] == payload && saved['id'] is String) {
        operation = saved['id'] as String;
      }
    }
    final draft = ConnectedRegistrationDraft(origin, operation, details);
    await draft.save(store);
    return draft;
  }

  Future<void> save(GuestLibrary store, {String? resolvedEdition}) =>
      store.setPreference(
        _key,
        jsonEncode({
          'origin': origin,
          'editionId': resolvedEdition ?? editionId,
          'operation': operation,
          'destination': details.destination,
          'quantity': details.quantity,
          'book': details.book.toJson(),
          if (details.cover case final image?) 'cover': base64Encode(image),
        }),
      );

  Future<void> clear(GuestLibrary store) async {
    await store.setPreference('draft:$origin', '');
    await store.setPreference('connected-pending:$origin', '');
    await store.setPreference(_key, '');
  }
}
