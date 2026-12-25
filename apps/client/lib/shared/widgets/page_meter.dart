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
    this.calendarMonth,
    this.onChangeMonth,
  });

  final ReadingPages pages;
  final VoidCallback? onRegister;
  final VoidCallback? onGoal;
  final bool isToday;
  final bool showHistory;
  final String? selectedDay;
  final ValueChanged<String>? onSelectDay;
  final DateTime? calendarMonth;
  final ValueChanged<DateTime>? onChangeMonth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final goal = pages.goal;
    final progress = goal != null && goal > 0
        ? (pages.today / goal).clamp(0.0, 1.0)
        : 0.0;
    final history = pages.history ?? const [];
    final recentHistory = history.length > 7
        ? history.sublist(history.length - 7)
        : history;
    final highest = recentHistory.fold(
      1,
      (total, entry) => max(total, entry.pages),
    );
    final month = calendarMonth ?? DateTime.now();
    final monthStart = DateTime(month.year, month.month);
    final monthDays = DateTime(month.year, month.month + 1, 0).day;
    final leadingDays = monthStart.weekday - 1;
    final calendarCells = ((leadingDays + monthDays + 6) ~/ 7) * 7;
    final historyByDay = {for (final entry in history) entry.day: entry.pages};
    const monthNames = [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ];
    String dateKey(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final isCurrentMonth =
        month.year == today.year && month.month == today.month;
    final automatic = pages.automaticToday;
    final total = pages.total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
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
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Mês anterior',
                      onPressed: onChangeMonth == null
                          ? null
                          : () => onChangeMonth!(
                              DateTime(month.year, month.month - 1),
                            ),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '${monthNames[month.month - 1]} ${month.year}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próximo mês',
                      onPressed: onChangeMonth == null || isCurrentMonth
                          ? null
                          : () => onChangeMonth!(
                              DateTime(month.year, month.month + 1),
                            ),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final label in ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'])
                      Expanded(
                        child: Center(
                          child: Text(label, style: TextStyle(fontSize: 12)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.15,
                  children: [
                    for (var index = 0; index < calendarCells; index++)
                      if (index < leadingDays ||
                          index >= leadingDays + monthDays)
                        const SizedBox.shrink()
                      else
                        Builder(
                          builder: (context) {
                            final dayNumber = index - leadingDays + 1;
                            final date = DateTime(
                              month.year,
                              month.month,
                              dayNumber,
                            );
                            final key = dateKey(date);
                            final pagesRead = historyByDay[key] ?? 0;
                            final selected = selectedDay == key;
                            final future = date.isAfter(todayDate);
                            return Tooltip(
                              message: '$dayNumber · $pagesRead páginas',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: onSelectDay == null || future
                                    ? null
                                    : () => onSelectDay!(key),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? colors.primaryContainer
                                        : pagesRead > 0
                                        ? colors.secondaryContainer.withValues(
                                            alpha: .55,
                                          )
                                        : colors.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: selected
                                          ? colors.primary
                                          : colors.outlineVariant.withValues(
                                              alpha: .5,
                                            ),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$dayNumber',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontWeight: selected
                                                  ? FontWeight.bold
                                                  : null,
                                            ),
                                      ),
                                      if (pagesRead > 0)
                                        Text(
                                          '$pagesRead',
                                          style: theme.textTheme.labelSmall,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Últimos 7 dias', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final day in recentHistory)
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
      ),
    );
  }
}
