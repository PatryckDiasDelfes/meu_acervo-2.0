import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/epub_history_repository.dart';

class EpubHistoryCard extends StatefulWidget {
  const EpubHistoryCard({
    super.key,
    required this.owner,
    required this.day,
    required this.history,
  });

  final String owner, day;
  final EpubHistoryRepository history;

  @override
  State<EpubHistoryCard> createState() => _EpubHistoryCardState();
}

class _EpubHistoryCardState extends State<EpubHistoryCard> {
  late Stream<EpubHistoryTotals> _totals = _watch();

  Stream<EpubHistoryTotals> _watch() =>
      widget.history.watch(widget.owner, day: widget.day).distinct();

  @override
  void didUpdateWidget(EpubHistoryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.owner != oldWidget.owner ||
        widget.day != oldWidget.day ||
        widget.history != oldWidget.history) {
      _totals = _watch();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<EpubHistoryTotals>(
    key: ValueKey(_totals),
    stream: _totals,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Histórico EPUB indisponível');
      final totals = snapshot.data;
      if (totals == null) return const SizedBox.shrink();
      return Card(
        child: ListTile(
          title: Text('EPUB · ${totals.daily} páginas no dia'),
          subtitle: Text(
            'Foliate neste aparelho · ${totals.accumulated} páginas acumuladas. '
            'Contagem separada dos registros manuais.',
          ),
        ),
      );
    },
  );
}
