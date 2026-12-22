import 'package:material_ui/material_ui.dart';

/// Shared acquisition and inventory editor used by both registration contexts.
/// Values are supplied by each context's own controllers.
class BookRegistrationInventoryFields extends StatelessWidget {
  const BookRegistrationInventoryFields({
    super.key,
    required this.source,
    required this.paid,
    required this.value,
    required this.series,
    required this.volume,
    required this.total,
    required this.dateLabel,
    required this.onChooseDate,
    this.history,
    this.onSourceChanged,
    this.onPaidChanged,
    this.onValueChanged,
    this.onSeriesChanged,
    this.onVolumeChanged,
    this.onTotalChanged,
  });

  final TextEditingController source;
  final TextEditingController paid;
  final TextEditingController value;
  final TextEditingController series;
  final TextEditingController volume;
  final TextEditingController total;
  final TextEditingController? history;
  final String dateLabel;
  final VoidCallback onChooseDate;
  final ValueChanged<String>? onSourceChanged;
  final ValueChanged<String>? onPaidChanged;
  final ValueChanged<String>? onValueChanged;
  final ValueChanged<String>? onSeriesChanged;
  final ValueChanged<String>? onVolumeChanged;
  final ValueChanged<String>? onTotalChanged;

  String? _validateMoney(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty || RegExp(r'^\d{1,8}([,.]\d{1,2})?
      return null;
    }
    return 'Use 29,90, sem separador de milhar.';
  }

  String? _validateInteger(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty || RegExp(r'^\d+$').hasMatch(raw)) return null;
    return 'Use números inteiros.';
  }

  Widget _field(
    String label,
    TextEditingController controller,
    ValueChanged<String>? changed, {
    bool money = false,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, counterText: ''),
      maxLength: number ? 5 : 120,
      keyboardType: money || number
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      onChanged: changed,
      validator: money
          ? _validateMoney
          : number
          ? _validateInteger
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => ExpansionTile(
    maintainState: true,
    tilePadding: EdgeInsets.zero,
    title: const Text('Aquisição, valor e série'),
    children: [
      _field('Origem da aquisição', source, onSourceChanged),
      ListTile(
        title: Text(dateLabel),
        leading: const Icon(Icons.event),
        onTap: onChooseDate,
      ),
      _field('Preço pago por exemplar (R\$)', paid, onPaidChanged, money: true),
      _field(
        'Avaliação por exemplar (R\$)',
        value,
        onValueChanged,
        money: true,
      ),
      _field('Série', series, onSeriesChanged),
      _field('Volume', volume, onVolumeChanged, number: true),
      _field(
        'Total de volumes (opcional)',
        total,
        onTotalChanged,
        number: true,
      ),
      if (history case final controller?)
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 12),
          child: TextFormField(
            controller: controller,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Histórico de aquisição (uma entrada por linha)',
            ),
          ),
        ),
    ],
  );
}
).hasMatch(raw)) {
      return null;
    }
    return 'Use 29,90, sem separador de milhar.';
  }

  String? _validateInteger(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty || RegExp(r'^\d+$').hasMatch(raw)) return null;
    return 'Use números inteiros.';
  }

  Widget _field(
    String label,
    TextEditingController controller,
    ValueChanged<String>? changed, {
    bool money = false,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, counterText: ''),
      maxLength: number ? 5 : 120,
      keyboardType: money || number
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      onChanged: changed,
      validator: money
          ? _validateMoney
          : number
          ? _validateInteger
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => ExpansionTile(
    maintainState: true,
    tilePadding: EdgeInsets.zero,
    title: const Text('Aquisição, valor e série'),
    children: [
      _field('Origem da aquisição', source, onSourceChanged),
      ListTile(
        title: Text(dateLabel),
        leading: const Icon(Icons.event),
        onTap: onChooseDate,
      ),
      _field(
        'Preço pago por exemplar (R\$)',
        paid,
        onPaidChanged,
        money: true,
      ),
      _field(
        'Avaliação por exemplar (R\$)',
        value,
        onValueChanged,
        money: true,
      ),
      _field('Série', series, onSeriesChanged),
      _field('Volume', volume, onVolumeChanged, number: true),
      _field(
        'Total de volumes (opcional)',
        total,
        onTotalChanged,
        number: true,
      ),
      if (history case final controller?)
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 12),
          child: TextFormField(
            controller: controller,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Histórico de aquisição (uma entrada por linha)',
            ),
          ),
        ),
    ],
  );
}
