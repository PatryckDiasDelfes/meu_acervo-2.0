import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/settings/data/book_currency_preference.dart';

import 'inventory_money_field.dart';
import '../controllers/inventory_controller.dart';

class InventoryFields extends StatefulWidget {
  const InventoryFields(
    this.editor, {
    super.key,
    this.defaultPaid = false,
    this.defaultValue = false,
    this.expanded = false,
  });
  final InventoryEditor editor;
  final bool defaultPaid, defaultValue, expanded;

  @override
  State<InventoryFields> createState() => _InventoryFieldsState();
}

class _InventoryFieldsState extends State<InventoryFields> {
  InventoryEditor get editor => widget.editor;
  bool _paidTouched = false, _valueTouched = false;

  @override
  void initState() {
    super.initState();
    if (widget.defaultPaid || widget.defaultValue) _restoreDefault();
  }

  Future<void> _restoreDefault() async {
    try {
      final currency = await const BookCurrencyPreference().load();
      if (!mounted) return;
      setState(() {
        if (widget.defaultPaid && !_paidTouched) editor.paidCurrency = currency;
        if (widget.defaultValue && !_valueTouched) {
          editor.valueCurrency = currency;
        }
      });
    } catch (_) {
      // BRL is used if the preference cannot be read.
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      String label,
      String initial,
      ValueChanged<String> change, {
      bool number = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextFormField(
        initialValue: initial,
        decoration: InputDecoration(labelText: label, counterText: ''),
        maxLength: number ? 5 : 120,
        keyboardType: number ? TextInputType.number : null,
        onChanged: (v) => change(v.trim()),
        validator: (v) {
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
      initiallyExpanded: widget.expanded,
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
        InventoryMoneyField(
          key: const ValueKey('paid'),
          label: 'Preço pago por exemplar',
          currency: editor.paidCurrency,
          amount: editor.paid,
          onAmount: (amount) {
            _paidTouched = true;
            if (amount != null) editor.paid = amount;
          },
          onCurrency: (currency) => setState(() {
            _paidTouched = true;
            editor.paidCurrency = currency;
          }),
        ),
        InventoryMoneyField(
          key: const ValueKey('value'),
          label: 'Avaliação por exemplar',
          currency: editor.valueCurrency,
          amount: editor.value,
          onAmount: (amount) {
            _valueTouched = true;
            if (amount != null) editor.value = amount;
          },
          onCurrency: (currency) => setState(() {
            _valueTouched = true;
            editor.valueCurrency = currency;
          }),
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
