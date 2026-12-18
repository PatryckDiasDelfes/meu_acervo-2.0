import 'dart:convert';

import '../../../catalog/data/book_lookup.dart';
import '../../data/guest_library.dart';

String barcode(String raw) => isbn13(raw) ?? '';

/// Coordena o estado de conferência e as projeções da coleção do visitante.
///
/// A Page e os widgets apresentam os resultados; a persistência continua
/// delegada ao repositório local recebido por callback.
class CollectorController {
  final Future<void> Function(String id, String tag, String position)? annotate;
  CollectorController(this.books, this.save, {this.annotate}) {
    for (final book in books) {
      final code = barcode(book.isbn);
      codes[book.id] = code;
      search[book.id] =
          '${book.title} ${book.author} ${book.isbn} $code ${book.location} ${book.inventory.series}'
              .toLowerCase();
      if (code.isNotEmpty) (index[code] ??= []).add(book);
    }
  }
  final search = <String, String>{}, codes = <String, String>{};
  final List<GuestCopy> books;
  final Future<void> Function(String) save;
  final index = <String, List<GuestCopy>>{};
  Map<String, dynamic> data = {};
  void load(String? value) {
    if (value != null) data = jsonDecode(value);
  }

  String get filter => data['filter'] ?? '';
  List<String> get wishes => List<String>.from(data['wishes'] ?? []);
  String tag(GuestCopy b) => data['tag:${b.id}'] ?? '';
  String position(GuestCopy b) => data['position:${b.id}'] ?? '';
  bool checked(GuestCopy b) => data['seen:${b.id}'] == true;
  Future<void> update(Map<String, dynamic> patch) async {
    final next = {...data, ...patch};
    if (annotate != null && patch.keys.any((k) => k.startsWith('tag:'))) {
      final id = patch.keys
          .firstWhere((k) => k.startsWith('tag:'))
          .substring(4);
      await annotate!(id, next['tag:$id'], next['position:$id']);
    } else {
      await save(jsonEncode(next));
    }
    data = next;
  }

  Future<void> removeWish(int index) {
    final updated = wishes..removeAt(index);
    return update({'wishes': updated});
  }

  Future<void> reorder(List<GuestCopy> visible, int old, int next) {
    final order = visible.map((book) => book.id).toList();
    order.insert(next, order.removeAt(old));
    return update({'order': order});
  }

  List<GuestCopy> matches(String query, String mode) {
    final terms = query.toLowerCase().trim().split(RegExp(r'\s+'));
    if (mode == 'Todos' && query.isEmpty) return List.of(books);
    final year = mode == 'Este ano' ? DateTime.now().year.toString() : '';
    final result = books.where((b) {
      if (mode == 'Pendentes' && checked(b)) return false;
      if (mode == 'Incompletos' &&
          b.author.isNotEmpty &&
          codes[b.id]!.isNotEmpty &&
          b.location.isNotEmpty) {
        return false;
      }
      if (mode == 'Duplicados' && (index[codes[b.id]]?.length ?? 0) < 2) {
        return false;
      }
      if (mode == 'Especiais' && tag(b).isEmpty) return false;
      if (mode == 'Este ano' && !b.inventory.date.startsWith(year)) {
        return false;
      }
      if (query.isEmpty) return true;
      final text = search[b.id]!;
      return terms.every(
        (term) =>
            text.contains(term) ||
            tag(b).toLowerCase().contains(term) ||
            position(b).toLowerCase().contains(term),
      );
    }).toList();
    if (mode == 'Linha do tempo') {
      result.sort((a, b) => b.inventory.date.compareTo(a.inventory.date));
    }
    if (mode == 'Minha ordem') {
      final order = List<String>.from(data['order'] ?? []);
      final rank = {for (final (i, id) in order.indexed) id: i};
      result.sort(
        (a, b) =>
            (rank[a.id] ?? order.length).compareTo(rank[b.id] ?? order.length),
      );
    }
    if (mode == 'Estante') {
      final entries = [
        for (final b in result) (b, '${b.location} ${position(b)}'),
      ];
      entries.sort((a, b) => a.$2.compareTo(b.$2));
      for (var i = 0; i < entries.length; i++) {
        result[i] = entries[i].$1;
      }
    }
    return result;
  }
}
