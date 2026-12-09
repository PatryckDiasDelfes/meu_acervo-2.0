import 'package:material_ui/material_ui.dart';
import 'package:hive_ce/hive.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import '../../domain/epub_library_statistics.dart';

/// Painel de indicadores calculados exclusivamente a partir da biblioteca local.
class EpubLibraryStatisticsPage extends StatelessWidget {
  const EpubLibraryStatisticsPage({super.key, required this.library});

  final Box<dynamic> library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
      body: StreamBuilder<BoxEvent>(
        stream: library.watch(),
        builder: (context, snapshot) {
          final statistics = EpubLibraryStatistics.fromBooks(library.values);
          final percent = (statistics.averageProgress * 100).round();

          if (statistics.totalBooks == 0) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PageIntro(
                        eyebrow: 'Sua biblioteca digital',
                        title: 'Ainda sem estatísticas',
                        description:
                            'Importe seu primeiro EPUB para acompanhar o progresso, os destaques e os marcadores da sua leitura.',
                        icon: Icons.auto_graph_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Sua biblioteca digital',
                title: 'Estatísticas da leitura',
                description:
                    'Indicadores calculados a partir dos livros e registros disponíveis neste dispositivo.',
                icon: Icons.insights_outlined,
              ),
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
              Text('Registros de leitura', style: theme.textTheme.titleMedium),
              metric(
                'Destaques e sublinhados',
                statistics.totalAnnotations,
                Icons.highlight_outlined,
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
          );
        },
      ),
    );
  }
}
