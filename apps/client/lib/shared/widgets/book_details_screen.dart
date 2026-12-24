import 'package:material_ui/material_ui.dart';

import 'book_details_header.dart';

typedef BookDetailsAction = ({String label, VoidCallback run});

typedef BookDetailsCopy = ({
  String? shelf,
  String? condition,
  List<BookDetailsAction> actions,
});

class BookDetailsScreen extends StatelessWidget {
  const BookDetailsScreen({
    super.key,
    required this.title,
    required this.author,
    required this.cover,
    required this.edit,
    required this.copyCount,
    required this.copyAt,
    required this.reading,
    required this.review,
    this.editionDetails = const [],
  });

  final String title;
  final String? author;
  final Widget cover, reading;
  final Widget? review;
  final VoidCallback edit;
  final int copyCount;
  final BookDetailsCopy Function(int) copyAt;
  final List<String> editionDetails;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detalhes do livro')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                sliver: SliverList.list(
                  children: [
                    BookDetailsHeader(
                      title: title,
                      author: author,
                      cover: cover,
                      edit: edit,
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      child: Text(
                        'Exemplares ($copyCount)',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: copyCount,
                  itemBuilder: (_, index) =>
                      _CopyTile(copy: copyAt(index), number: index + 1),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                sliver: SliverList.list(
                  children: [
                    reading,
                    ?review,
                    if (editionDetails.isNotEmpty)
                      ExpansionTile(
                        title: const Text('Dados da edição'),
                        children: [
                          for (final detail in editionDetails)
                            ListTile(title: Text(detail)),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CopyTile extends StatelessWidget {
  const _CopyTile({required this.copy, required this.number});

  final BookDetailsCopy copy;
  final int number;

  @override
  Widget build(BuildContext context) {
    final shelf = copy.shelf?.trim() ?? '';
    final condition = copy.condition?.trim() ?? '';
    return Card(
      child: ListTile(
        title: Text('Exemplar $number'),
        subtitle: Text(
          [
            if (shelf.isEmpty) 'Sem estante' else shelf,
            if (condition.isNotEmpty) condition,
          ].join(' · '),
        ),
        trailing: PopupMenuButton<BookDetailsAction>(
          tooltip: 'Ações do exemplar $number',
          icon: const Icon(Icons.more_horiz),
          onSelected: (action) => action.run(),
          itemBuilder: (_) => [
            for (final action in copy.actions)
              PopupMenuItem(value: action, child: Text(action.label)),
          ],
        ),
      ),
    );
  }
}
