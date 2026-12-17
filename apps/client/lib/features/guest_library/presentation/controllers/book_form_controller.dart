import 'dart:convert';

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
  String location,
  String isbn,
});

class BookFormController {
  BookFormController(this.library, this.origin, this.initialShelves);
  final GuestLibrary library;
  final String origin;
  final List<String> initialShelves;
  final _lookup = BookLookup(http.Client());
  Future<BookSuggestion?> lookup(String isbn) => _lookup.lookup(isbn);
  void dispose() => _lookup.close();

  Future<List<String>> shelves(String target) async {
    final names = target == origin
        ? initialShelves
        : await library.shelves(target);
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
      'location': draft.location,
      'isbn': draft.isbn,
    }),
  );
}
