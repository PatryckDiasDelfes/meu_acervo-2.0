import 'package:material_ui/material_ui.dart';

import '../controllers/financial_report_controller.dart';

class SummaryPage extends StatefulWidget {
  const SummaryPage(this.report, {super.key});

  final FinancialReportController report;

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  FinancialReportController get report => widget.report;
  DateTimeRange? _period;
  bool _loading = false;

  Future<void> _open(String? id) async {
    if (id == null || id == report.selected || _loading) return;
    setState(() => _loading = true);
    try {
      await report.select(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível carregar o acervo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choosePeriod() async {
    final now = DateTime.now();
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1800),
      lastDate: now,
      initialDateRange: _period,
    );
    if (!mounted || dates == null) return;
    setState(() {
      _period = dates;
      report.start = dates.start;
      report.end = DateTime(dates.end.year, dates.end.month, dates.end.day + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final (:totals, :count, :withoutPaid, :withoutValue) = report.report;
    final local = MaterialLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Resumo do acervo')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text('Relatório financeiro', style: text.headlineSmall),
          const SizedBox(height: 12),
          if (report.collections.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey((report.selected, _loading)),
              initialValue: report.selected,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Acervo'),
              items: [
                for (final item in report.collections)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: _loading ? null : _open,
            ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: ValueKey((report.selected, report.shelf)),
            initialValue: report.shelf == null
                ? -1
                : report.shelves.indexOf(report.shelf!),
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Estante'),
            items: [
              const DropdownMenuItem(
                value: -1,
                child: Text('Todas as estantes'),
              ),
              for (final (index, shelf) in report.shelves.indexed)
                DropdownMenuItem(
                  value: index,
                  child: Text(shelf.isEmpty ? 'Sem estante' : shelf),
                ),
            ],
            onChanged: _loading
                ? null
                : (index) {
                    if (index != null) {
                      setState(
                        () => report.shelf = index < 0
                            ? null
                            : report.shelves[index],
                      );
                    }
                  },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _choosePeriod,
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  _period == null
                      ? 'Período de aquisição'
                      : '${local.formatShortDate(_period!.start)} – ${local.formatShortDate(_period!.end)}',
                ),
              ),
              if (_period != null)
                TextButton(
                  onPressed: () => setState(() {
                    _period = null;
                    report.start = report.end = null;
                  }),
                  child: const Text('Limpar período'),
                ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          ListTile(title: Text('$count exemplares')),
          ListTile(
            title: const Text('Investimento registrado'),
            subtitle: Text(
              '${totals.paid.display}\nSem preço informado: $withoutPaid',
            ),
          ),
          ListTile(
            title: const Text('Avaliação informada'),
            subtitle: Text(
              '${totals.value.display}\nSem avaliação informada: $withoutValue',
            ),
          ),
          const Divider(),
          Text('Volumes faltantes', style: text.titleLarge),
          const Text(
            'Sem total informado, são considerados os volumes até o maior cadastrado.',
          ),
          if (totals.missing.isEmpty)
            const Text('Informe série e volume ao editar um exemplar.'),
          for (final entry in totals.missing.entries)
            ListTile(title: Text(entry.key), subtitle: Text(entry.value)),
        ],
      ),
    );
  }
}
