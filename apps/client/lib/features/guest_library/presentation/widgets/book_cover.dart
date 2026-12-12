import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/guest_library.dart';

class BookCover extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Icon(
          Icons.menu_book_outlined,
          size: width * .48,
          color: colors.onPrimaryContainer,
        ),
      ),
    );
    Widget image(Uint8List bytes) => Image.memory(
      bytes,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
          .round()
          .clamp(64, 480),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: width,
        height: width * 1.4,
        child: preview != null
            ? image(preview!)
            : FutureBuilder<Uint8List?>(
                key: ValueKey(book.editionKey),
                future: library.cover(book.editionKey),
                builder: (_, snapshot) =>
                    snapshot.data == null ? fallback : image(snapshot.data!),
              ),
      ),
    );
  }
}
