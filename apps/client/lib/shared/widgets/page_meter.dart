import 'dart:math';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';

String pageMeterDay() => DateTime.now().toIso8601String().substring(0, 10);

class PageMeter extends StatelessWidget {
  const PageMeter({
    super.key,
    required this.pages,
    this.onRegister,
    this.onGoal,
    this.isToday = true,
    this.showHistory = false,
    this.selectedDay,
    this.onSelectDay,
  });

  final ReadingPages pages;
  final VoidCallback? onRegister;
  final VoidCallback? onGoal;
  final bool isToday;
  final bool showHistory;
  final String? selectedDay;
  final ValueChanged<String>? onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final goal = pages.goal;
    final progress = goal != null && goal > 0
        ? (pages.today / goal).clamp(0.0, 1.0)
        : 0.0;
    final history = pages.history ?? const [];
    final highest = history.fold(1, (total, entry) => max(total, entry.pages));
    final automatic = pages.automaticToday;
    final total = pages.total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Paginômetro', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox.square(
                  dimension: 68,
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      ExcludeSemantics(
                        child: CircularProgressIndicator(
                          value: progress,
                          color: colors.secondary,
                          backgroundColor: colors.surfaceContainerHigh,
                          strokeWidth: 6,
                        ),
                      ),
                      Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${pages.today}',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pages.today} páginas ${isToday ? 'hoje' : 'no dia selecionado'}',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (goal == null)
                        const Text('Meta diária opcional')
                      else if (goal > 0 && pages.today >= goal)
                        Text('Meta de $goal páginas alcançada!'),
                      if (goal != null && (goal <= 0 || pages.today < goal))
                        Text('Meta diária de $goal páginas'),
                    ],
                  ),
                ),
              ],
            ),
            if (showHistory && (total != null || automatic != null)) ...[
              const SizedBox(height: 12),
              if (total != null)
                Text(
                  '$total páginas lidas · ${pages.catalogued ?? 0} catalogadas',
                ),
              if (automatic != null)
                Text(
                  '$automatic automáticas · ${pages.rereadToday ?? 0} de releitura · ${pages.today - automatic} manuais adicionadas',
                ),
            ],
            if (showHistory && history.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Últimos 7 dias', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in history)
                    Expanded(
                      child: Tooltip(
                        message: '${day.day} · ${day.pages} páginas',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: onSelectDay == null
                              ? null
                              : () => onSelectDay!(day.day),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: selectedDay == day.day
                                  ? colors.primaryContainer.withValues(
                                      alpha: .65,
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(8),
                              border: selectedDay == day.day
                                  ? Border.all(
                                      color: colors.primary.withValues(
                                        alpha: .55,
                                      ),
                                    )
                                  : null,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${day.pages}',
                                  style: theme.textTheme.labelSmall,
                                ),
                                const SizedBox(height: 4),
                                FractionallySizedBox(
                                  widthFactor: .72,
                                  child: Container(
                                    height: max(4, 48 * day.pages / highest),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: colors.primaryContainer,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  day.day.substring(8),
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (onRegister != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRegister,
                icon: const Icon(LucideIcons.plus),
                label: const Text('Registrar páginas'),
              ),
            ],
            if (onGoal != null)
              TextButton(onPressed: onGoal, child: const Text('Editar meta')),
          ],
        ),
      ),
    );
  }
}
