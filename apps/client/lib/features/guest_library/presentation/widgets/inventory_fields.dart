import 'package:material_ui/material_ui.dart';

import '../../data/inventory.dart';
import '../controllers/inventory_controller.dart';

class InventoryFields extends StatelessWidget {
  const InventoryFields(this.editor, {super.key});
  final InventoryEditor editor;
  @override
  Widget build(BuildContext context) {
    Widget field(
      String label,
      String initial,
      ValueChanged<String> change, {
      bool money = false,
      bool number = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextFormField(
        initialValue: initial,
        decoration: InputDecoration(labelText: label, counterText: ''),
        maxLength: number ? 5 : 120,
        keyboardType: money || number
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        onChanged: (v) => change(v.trim()),
        validator: (v) {
          if (money && cents(v ?? '') == null) {
            return 'Use 29,90, sem separador de milhar.';
          }
          if (number &&
              v != null &&
              v.isNotEmpty &&
              !RegExp(r'^\d+$').hasMatch(v)) {
            return 'Use números inteiros.';
          }
          return null;
        },
      ),
    );
    return ExpansionTile(
      maintainState: true,
      tilePadding: EdgeInsets.zero,
      title: const Text('Aquisição, valor e série'),
      children: [
        field('Origem da aquisição', editor.source, (s) => editor.source = s),
        StatefulBuilder(
          builder: (context, refresh) => ListTile(
            title: Text(
              editor.date.isEmpty ? 'Data da aquisição' : editor.date,
            ),
            leading: const Icon(Icons.event),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                firstDate: DateTime(1800),
                lastDate: DateTime.now(),
              );
              if (context.mounted && picked != null) {
                refresh(
                  () => editor.date = picked.toIso8601String().split('T').first,
                );
              }
            },
          ),
        ),
        field(
          'Preço pago por exemplar (R\$)',
          editor.paid == 0 ? '' : reais(editor.paid).substring(3),
          (v) => editor.paid = cents(v) ?? 0,
          money: true,
        ),
        field(
          'Avaliação por exemplar (R\$)',
          editor.value == 0 ? '' : reais(editor.value).substring(3),
          (v) => editor.value = cents(v) ?? 0,
          money: true,
        ),
        field('Série', editor.series, (s) => editor.series = s),
        field(
          'Volume',
          editor.volume == 0 ? '' : '${editor.volume}',
          (s) => editor.volume = int.tryParse(s) ?? 0,
          number: true,
        ),
        field(
          'Total de volumes (opcional)',
          editor.total == 0 ? '' : '${editor.total}',
          (s) => editor.total = int.tryParse(s) ?? 0,
          number: true,
        ),
      ],
    );
  }
}
