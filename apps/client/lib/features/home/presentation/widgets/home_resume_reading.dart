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
  Stream<EpubReadingSummary?>? _book;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _book = EpubLibraryRepository(widget.accountId).watchReading();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<EpubReadingSummary?>(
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
            detail: [
              ?book.chapter,
              '${(book.progress * 100).round()}% de progresso',
              if (book.savedAt case final time?)
                'Posição salva às ${TimeOfDay.fromDateTime(time.toLocal()).format(context)}',
            ].join(' · '),
            actionLabel: 'Retomar EPUB',
            onTap: () => widget.open(book.id),
          ),
        );
      },
    );
  }
}
