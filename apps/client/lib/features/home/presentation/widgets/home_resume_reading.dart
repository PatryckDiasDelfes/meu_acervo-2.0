import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../epub/data/epub_library_repository.dart';
import 'home_action_card.dart';

class HomeResumeReading extends StatefulWidget {
  const HomeResumeReading({
    super.key,
    required this.accountId,
    required this.open,
  });

  final String accountId;
  final ValueChanged<String> open;

  @override
  State<HomeResumeReading> createState() => _HomeResumeReadingState();
}

class _HomeResumeReadingState extends State<HomeResumeReading> {
  late final _book = EpubLibraryRepository(widget.accountId).watchReading();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<({String id, String title})?>(
      stream: _book,
      builder: (context, snapshot) {
        final book = snapshot.data;
        if (book == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: HomeActionCard(
            icon: LucideIcons.bookOpenText,
            title: 'Continuar leitura',
            description: book.title,
            actionLabel: 'Retomar EPUB',
            onTap: () => widget.open(book.id),
          ),
        );
      },
    );
  }
}
