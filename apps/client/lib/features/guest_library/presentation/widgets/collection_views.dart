import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/guest_library.dart';
import '../../application/controllers/collector_controller.dart';

class VirtualShelf extends StatelessWidget {
  const VirtualShelf(this.books, this.controller, {super.key});
  final List<GuestCopy> books;
  final CollectorController controller;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [
      (scheme.primaryContainer, scheme.onPrimaryContainer),
      (scheme.secondaryContainer, scheme.onSecondaryContainer),
      (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    ];
    return LayoutBuilder(
      builder: (context, size) {
        final count = (size.maxWidth / 54).floor().clamp(1, 20);
        return ListView.builder(
          itemCount: (books.length / count).ceil(),
          itemBuilder: (context, row) {
            final start = row * count;
            final end = (start + count).clamp(0, books.length);
            return Container(
              height: 212,
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: scheme.outlineVariant, width: 8),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = start; i < end; i++)
                    Builder(
                      builder: (ctx) {
                        final b = books[i];
                        final (bg, fg) =
                            colors[b.title.hashCode % colors.length];
                        return Semantics(
                          button: true,
                          label: '${b.title}, ${b.location}',
                          excludeSemantics: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: Material(
                              color: bg,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                              child: InkWell(
                                onTap: () => showModalBottomSheet<void>(
                                  context: ctx,
                                  showDragHandle: true,
                                  builder: (_) => SafeArea(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            b.title,
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .titleLarge,
                                          ),
                                          Text(b.author),
                                          Text(
                                            [
                                                  b.location,
                                                  controller.position(b),
                                                  controller.tag(b),
                                                ]
                                                .where((s) => s.isNotEmpty)
                                                .join(' • '),
                                          ),
                                          Text(
                                            'Valor pago ${b.inventory.paidCurrency.format(b.inventory.paid)}',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                child: SizedBox(
                                  width: ((size.maxWidth - 16) / count - 2)
                                      .clamp(1, 60),
                                  height: 180.0 - b.title.hashCode % 24,
                                  child: RotatedBox(
                                    quarterTurns: 1,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Center(
                                        child: Text(
                                          b.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class AcquisitionReview extends StatelessWidget {
  const AcquisitionReview(this.books, {super.key});
  final List<GuestCopy> books;
  @override
  Widget build(BuildContext context) {
    final months =
        <String, ({int count, BookMoneyTotals paid, BookMoneyTotals value})>{};
    for (final b in books) {
      final v = b.inventory;
      final key = v.date.length < 7 || DateTime.tryParse(v.date) == null
          ? 'Sem data'
          : v.date.substring(0, 7);
      final old =
          months[key] ??
          (count: 0, paid: BookMoneyTotals(), value: BookMoneyTotals());
      months[key] = (
        count: old.count + 1,
        paid: old.paid..add(v.paidCurrency, v.paid),
        value: old.value..add(v.valueCurrency, v.value),
      );
    }
    final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
    final peak = months.values.fold<int>(
      1,
      (m, e) => e.count > m ? e.count : m,
    );
    return ListView.builder(
      itemCount: keys.length,
      itemBuilder: (_, i) {
        final key = keys[i], item = months[key]!;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  key == 'Sem data'
                      ? key
                      : '${key.substring(5)}/${key.substring(0, 4)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: item.count / peak,
                  semanticsLabel: '${item.count} exemplares',
                ),
                const SizedBox(height: 8),
                Text('${item.count} exemplares • Pago ${item.paid.display}'),
                Text('Avaliação informada ${item.value.display}'),
              ],
            ),
          ),
        );
      },
    );
  }
}
