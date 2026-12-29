import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';
import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/guest_library.dart';

class BookCover extends StatefulWidget {
  const BookCover(
    this.library,
    this.book, {
    super.key,
    this.width = 52,
    this.preview,
  });
  final GuestLibrary library;
  final GuestCopy book;
  final double width;
  final Uint8List? preview;

  @override
  State<BookCover> createState() => _BookCoverState();
}

class _BookCoverState extends State<BookCover> {
  late Future<Uint8List?> _cover;
  late int _generation;
  void _load() {
    _generation = widget.library.coverRevision;
    final library = widget.library, book = widget.book;
    _cover = widget.preview == null
        ? BookCoverResolver.shared.resolve(
            book.isbn,
            custom: () => library.coverFor(book),
          )
        : Future.value(widget.preview);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BookCover old) {
    super.didUpdateWidget(old);
    if (old.library != widget.library ||
        old.book.id != widget.book.id ||
        old.book.editionKey != widget.book.editionKey ||
        old.preview != widget.preview ||
        _generation != widget.library.coverRevision) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width, preview = widget.preview;
    final fallback = BookCoverPlaceholder(title: widget.book.title);
    Widget image(Uint8List bytes) => Image.memory(
      bytes,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
          .round()
          .clamp(64, 480),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: width,
        height: width * bookCoverHeightFactor,
        child: preview != null
            ? image(preview)
            : FutureBuilder<Uint8List?>(
                key: ValueKey(_cover),
                future: _cover,
                builder: (_, snapshot) =>
                    snapshot.data == null ? fallback : image(snapshot.data!),
              ),
      ),
    );
  }
}
