import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/money/book_currency.dart';

class InventoryMoneyField extends StatefulWidget {
  const InventoryMoneyField({
    super.key,
    required this.label,
    required this.currency,
    required this.amount,
    required this.onAmount,
    required this.onCurrency,
  });

  final String label;
  final BookCurrency currency;
  final int amount;
  final ValueChanged<int?> onAmount;
  final ValueChanged<BookCurrency> onCurrency;

  @override
  State<InventoryMoneyField> createState() => _InventoryMoneyFieldState();
}

class _InventoryMoneyFieldState extends State<InventoryMoneyField> {
  late final _controller = TextEditingController(
    text: widget.amount == 0 ? '' : widget.currency.formatNumber(widget.amount),
  );

  void _changeCurrency(BookCurrency? next) {
    if (next == null || next == widget.currency) return;
    final text = _controller.text;
    if (text.trim().isNotEmpty) {
      final cents = widget.currency.parse(text) ?? next.parse(text);
      if (cents != null) {
        _controller.text = next.formatNumber(cents);
        widget.onAmount(cents);
      }
    }
    widget.onCurrency(next);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _formatOnBlur(bool focused) {
    if (focused || _controller.text.trim().isEmpty) return;
    final cents = widget.currency.parse(_controller.text);
    if (cents != null) _controller.text = widget.currency.formatNumber(cents);
  }

  @override
  Widget build(BuildContext context) {
    final currency = widget.currency;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Focus(
                  onFocusChange: _formatOnBlur,
                  child: TextFormField(
                    controller: _controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Valor',
                      prefixText: '${currency.symbol} ',
                      hintText: currency.formatNumber(2990),
                    ),
                    onChanged: (text) => widget.onAmount(currency.parse(text)),
                    validator: (text) => currency.parse(text ?? '') == null
                        ? 'Exemplo: ${currency.formatNumber(123456)}'
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: DropdownButtonFormField<BookCurrency>(
                  key: ValueKey(currency),
                  initialValue: currency,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Moeda'),
                  items: [
                    for (final option in BookCurrency.values)
                      DropdownMenuItem(value: option, child: Text(option.code)),
                  ],
                  onChanged: _changeCurrency,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
