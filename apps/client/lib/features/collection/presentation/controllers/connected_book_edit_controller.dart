import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart'
    show BookEdit;
import 'package:meu_acervo/features/loans/domain/entities/organization.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

import '../../data/datasources/inventory_record_data_source.dart';
import '../../domain/entities/copy.dart';

class ConnectedBookEditController {
  ConnectedBookEditController({
    required this.api,
    required this.organization,
    required this.collection,
    required this.copy,
  }) : _record = InventoryRecord(api, collection, copy.id);

  final AcervoApi api;
  final OrganizationRepository organization;
  final String collection;
  final Copy copy;
  final InventoryRecord _record;
  final _shelves = <String, Map<String, String>>{};
  late final CopyLocation _location;
  late Inventory _savedInventory;
  late String _savedCondition;
  Uint8List? _savedCover;
  String? coverVersion;

  Future<void> loadCoverVersion() async {
    try {
      final result = await api.request(
        'collection/copies/${copy.id}/cover/version',
      );
      coverVersion = result is Map ? result['version'] as String? : null;
    } on LibraryFailure {
      coverVersion = null;
    }
  }

  Future<void> removeCover() async {
    final response = await api.request(
      'collection/copies/${copy.id}/cover/remove',
      body: {'expectedVersion': coverVersion ?? 'unknown'},
    );
    _rememberCoverVersion(response);
  }

  void _rememberCoverVersion(Object? response) {
    if (response is Map && response['version'] is String) {
      coverVersion = response['version'] as String;
    }
  }

  (String, String?)? _moveTarget;
  String? _moveOperation;

  bool get locationLocked => _location.loaned;

  Future<List<String>> shelves(String collection) async {
    final shelves = await organization.loadShelves(collection);
    final names = <String, String>{};
    for (final shelf in shelves) {
      var name = shelf.name;
      while (names.containsKey(name)) {
        name += ' · ${shelf.id}';
      }
      names[name] = shelf.id;
    }
    _shelves[collection] = names;
    return names.keys.toList();
  }

  Future<({GuestCopy book, List<String> shelves})> load() async {
    final (data, location, names) = await (
      _record.load(),
      organization.loadCopyLocation(collection, copy.id),
      shelves(collection),
    ).wait;
    _location = location;
    _savedCondition = data['condition'] as String? ?? '';
    _savedInventory = Inventory.fromJson(data);
    var shelfName = '';
    if (location.shelf case final shelf?) {
      final mapped = _shelves[collection]!.entries
          .where((entry) => entry.value == shelf.id)
          .firstOrNull;
      if (mapped == null) {
        throw const LibraryFailure(
          'A estante mudou. Abra o exemplar novamente.',
        );
      }
      shelfName = mapped.key;
    }
    final edition = copy.edition;
    return (
      shelves: names,
      book: GuestCopy(
        id: copy.id,
        workId: edition.workId,
        title: edition.title,
        author: edition.author ?? '',
        isbn: edition.isbn ?? '',
        publisher: edition.publisher ?? '',
        editionLabel: edition.label,
        location: shelfName,
        condition: _savedCondition,
        inventory: _savedInventory,
      ),
    );
  }

  Future<void> save(BookEdit edit) async {
    final book = edit.book;
    final shelf = _shelves[edit.destination]?[book.location];
    if (book.location.isNotEmpty && shelf == null) {
      throw const LibraryFailure('Escolha uma estante válida.');
    }
    final moved =
        edit.destination != collection || shelf != _location.shelf?.id;
    if (moved && locationLocked) {
      throw const LibraryFailure(
        'Devolva este exemplar para mudar sua localização.',
      );
    }
    final nextInventory = book.inventory.toJson()..remove('history');
    final savedInventory = _savedInventory.toJson()..remove('history');
    if (_savedCondition != book.condition ||
        !mapEquals(nextInventory, savedInventory)) {
      await _record.save(book.inventory, book.condition);
      _savedCondition = book.condition;
      _savedInventory = book.inventory;
    }
    if (edit.cover case final bytes?) {
      if (!identical(_savedCover, bytes)) {
        final response = await api.request(
          'collection/copies/${copy.id}/cover',
          body: {
            'data': base64Encode(bytes),
            'expectedVersion': coverVersion ?? 'unknown',
          },
        );
        _rememberCoverVersion(response);
        _savedCover = bytes;
      }
    }
    if (moved) {
      final target = (edit.destination, shelf);
      if (_moveTarget != target) {
        _moveTarget = target;
        _moveOperation = const Uuid().v4();
      }
      await api.request(
        'collection/acervos/$collection/batch',
        body: {
          'destination': edit.destination,
          'ids': [copy.id],
          'shelf': shelf,
          'expectedShelves': [_location.shelf?.id ?? '-'],
          'operationId': _moveOperation,
        },
      );
    }
  }
}
