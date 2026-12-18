import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

import '../../domain/epub_status.dart';

class EpubLibraryHeader extends StatelessWidget {
  const EpubLibraryHeader({
    super.key,
    required this.count,
    required this.capacity,
    required this.importing,
    required this.opening,
    required this.offlineMode,
    required this.grid,
    required this.filter,
    required this.errorMessage,
    required this.progress,
    required this.progressLabel,
    required this.importBooks,
    required this.pauseImport,
    required this.openMeter,
    required this.openChapters,
    required this.openStatistics,
    required this.changeLayout,
    required this.changeFilter,
  });

  final int count, capacity;
  final bool importing, opening, offlineMode, grid;
  final EpubReadingStatus? filter;
  final String? errorMessage, progressLabel;
  final double? progress;
  final VoidCallback importBooks,
      pauseImport,
      openMeter,
      openChapters,
      openStatistics;
  final ValueChanged<bool> changeLayout;
  final ValueChanged<EpubReadingStatus?> changeFilter;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PageIntro(
        eyebrow: 'Biblioteca digital',
        title: 'Continue de onde parou',
        description: '$count de $capacity EPUBs',
        icon: Icons.auto_stories_outlined,
      ),

      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          FilledButton.icon(
            onPressed: importing || count >= capacity ? null : importBooks,
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Importar EPUBs'),
          ),
          if (importing)
            TextButton.icon(
              onPressed: pauseImport,
              icon: const Icon(Icons.pause_circle_outline),
              label: const Text('Pausar importação'),
            ),
          if (!offlineMode)
            OutlinedButton.icon(
              onPressed: openMeter,
              icon: const Icon(Icons.speed_outlined),
              label: const Text('Paginômetro'),
            ),
          OutlinedButton.icon(
            onPressed: openStatistics,
            icon: const Icon(Icons.insights_outlined),
            label: const Text('Estatísticas'),
          ),
          if (!offlineMode)
            OutlinedButton.icon(
              onPressed: openChapters,
              icon: const Icon(Icons.format_list_numbered),
              label: const Text('Capítulos e volumes'),
            ),
        ],
      ),
      if (importing) ...[
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: progress,
          semanticsLabel: 'Importando vários arquivos EPUB',
        ),
        if (progressLabel != null) ...[
          const SizedBox(height: 6),
          Text(
            progressLabel!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
      if (opening) ...[
        const SizedBox(height: 8),
        const LinearProgressIndicator(
          semanticsLabel: 'Preparando abertura do EPUB',
        ),
      ],
      if (errorMessage case final error?) ...[
        const SizedBox(height: 8),
        Text(
          error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ],
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        selected: {grid},
        segments: const [
          ButtonSegment(
            value: true,
            icon: Icon(Icons.grid_view),
            label: Text('Grade'),
          ),
          ButtonSegment(
            value: false,
            icon: Icon(Icons.view_list),
            label: Text('Lista'),
          ),
        ],
        onSelectionChanged: (selection) => changeLayout(selection.single),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final status in [null, ...EpubReadingStatus.values])
            ChoiceChip(
              label: Text(status?.filterLabel ?? 'Todos'),
              selected: filter == status,
              onSelected: (_) => changeFilter(status),
            ),
        ],
      ),
    ],
  );
}
