import '../../../catalog/data/book_cover_resolver.dart';

import 'dart:convert';
import 'dart:typed_data';

import '../../data/book_cover_picker.dart';

import 'package:http/http.dart' as http;

import '../../../catalog/data/book_lookup.dart';
import '../../data/guest_library.dart';
import '../../data/inventory.dart';

typedef BookDraft = ({
  String destination,
  String condition,
  int quantity,
  Inventory inventory,
  String title,
  String author,
  String publisher,
  String editionLabel,
  String location,
  String isbn,
});

class BookFormController {
  BookFormController(
    this.library,
    this.origin,
    this.initialShelves, {
    this.shelvesFor,
  });
  final Future<List<String>> Function(String)? shelvesFor;
  final GuestLibrary library;
  final String origin;
  final List<String> initialShelves;
  late final _picker = BookCoverPicker();
  Future<BookCoverPhoto?> photograph() => _picker.photograph();
  Future<Uint8List?> pickCover({bool camera = false}) =>
      _picker.image(camera: camera);

  Future<Uint8List?> resolveCover(String isbn) => BookCoverResolver.shared
      .resolve(isbn, custom: () => library.cover('isbn:$isbn'));

  final _lookup = BookLookup(http.Client());
  Future<BookSuggestion?> lookup(String isbn) => _lookup.lookup(isbn);
  void dispose() => _lookup.close();

  Future<List<String>> shelves(String target) async {
    final names = target == origin
        ? initialShelves
        : await (shelvesFor?.call(target) ?? library.shelves(target));
    return names
        .where((name) => name.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  Future<BookDraft?> recover() async {
    final raw = await library.preference('draft:$origin');
    if (raw == null || raw.isEmpty) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return (
      destination: data['destination'] as String? ?? origin,
      condition: data['condition'] as String? ?? '',
      quantity: data['quantity'] as int? ?? 1,
      inventory: Inventory.fromJson(
        data['inventory'] as Map<String, dynamic>? ?? {},
      ),
      title: data['title'] as String? ?? '',
      author: data['author'] as String? ?? '',
      publisher: data['publisher'] as String? ?? '',
      editionLabel: data['editionLabel'] as String? ?? '',
      location: data['location'] as String? ?? '',
      isbn: data['isbn'] as String? ?? '',
    );
  }

  Future<void> save(BookDraft draft) => library.setPreference(
    'draft:$origin',
    jsonEncode({
      'condition': draft.condition,
      'quantity': draft.quantity,
      'destination': draft.destination,
      'inventory': draft.inventory.toJson(),
      'title': draft.title,
      'author': draft.author,
      'publisher': draft.publisher,
      'editionLabel': draft.editionLabel,
      'location': draft.location,
      'isbn': draft.isbn,
    }),
  );
}
