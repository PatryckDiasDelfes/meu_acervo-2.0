import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../domain/epub_library_statistics.dart';

/// Painel de indicadores calculados exclusivamente a partir da biblioteca local.
class EpubLibraryStatisticsPage extends StatelessWidget {
  const EpubLibraryStatisticsPage({super.key, required this.library});

  final Box<dynamic> library;

  @override
  Widget build(BuildContext context) {
    final statistics = EpubLibraryStatistics.fromBooks(library.values);
    final theme = Theme.of(context);
    final percent = (statistics.averageProgress * 100).round();

    Widget metric(String label, int value, IconData icon) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(label)),
            Text(
              '$value',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Estatísticas da leitura')),
      body: statistics.totalBooks == 0
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Importe um EPUB para começar a acompanhar sua biblioteca.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Progresso médio',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$percent%',
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          label:
                              'Progresso médio da biblioteca: $percent por cento',
                          child: LinearProgressIndicator(
                            value: statistics.averageProgress,
                            minHeight: 10,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Média do progresso salvo dos ${statistics.totalBooks} livros importados.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                metric(
                  'Livros na biblioteca',
                  statistics.totalBooks,
                  Icons.menu_book_outlined,
                ),
                metric(
                  'Concluídos',
                  statistics.finishedBooks,
                  Icons.check_circle_outline,
                ),
                metric(
                  'Em andamento',
                  statistics.readingBooks,
                  Icons.auto_stories_outlined,
                ),
                metric(
                  'Não iniciados',
                  statistics.unreadBooks,
                  Icons.bookmark_border,
                ),
                const SizedBox(height: 12),
                Text(
                  'Registros de leitura',
                  style: theme.textTheme.titleMedium,
                ),
                metric(
                  'Destaques e sublinhados',
                  statistics.totalAnnotations,
                  Icons.format_ink_highlighter,
                ),
                metric(
                  'Marcadores',
                  statistics.totalBookmarks,
                  Icons.bookmark_outline,
                ),
                const SizedBox(height: 8),
                Text(
                  'Os indicadores são calculados localmente com os dados disponíveis. '
                  'O progresso médio considera todos os livros importados; tempo de leitura '
                  'e páginas lidas não são estimados quando a engine não fornece dados confiáveis.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
