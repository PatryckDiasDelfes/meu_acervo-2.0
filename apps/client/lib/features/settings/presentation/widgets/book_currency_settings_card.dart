import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/money/book_currency.dart';

import '../../data/book_currency_preference.dart';

class BookCurrencySettingsCard extends StatefulWidget {
  const BookCurrencySettingsCard({super.key});

  @override
  State<BookCurrencySettingsCard> createState() =>
      _BookCurrencySettingsCardState();
}

class _BookCurrencySettingsCardState extends State<BookCurrencySettingsCard> {
  final _preference = const BookCurrencyPreference();
  BookCurrency _selected = BookCurrency.brl;
  bool _busy = true;
  int _selectionVersion = 0;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final saved = await _preference.load();
      if (mounted) setState(() => _selected = saved);
    } catch (_) {
      // Keep the default when local settings cannot be read.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(BookCurrency currency) async {
    setState(() => _busy = true);
    try {
      await _preference.save(currency);
      if (mounted) setState(() => _selected = currency);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar a moeda padrão.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _selectionVersion++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: DropdownButtonFormField<BookCurrency>(
        key: ValueKey((_selected, _selectionVersion)),
        initialValue: _selected,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Moeda padrão',
          helperText: 'Usada ao preencher novos valores neste dispositivo.',
          helperMaxLines: 2,
        ),
        items: [
          for (final currency in BookCurrency.values)
            DropdownMenuItem(
              value: currency,
              child: Text('${currency.label} (${currency.code})'),
            ),
        ],
        onChanged: _busy
            ? null
            : (currency) {
                if (currency != null) _select(currency);
              },
      ),
    ),
  );
}
