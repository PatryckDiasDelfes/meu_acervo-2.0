import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BookCurrencyPreference {
  const BookCurrencyPreference();

  static const key = 'default_book_currency';

  Future<BookCurrency> load() async => BookCurrency.fromCode(
    (await SharedPreferences.getInstance()).getString(key),
  );

  Future<void> save(BookCurrency currency) async {
    final saved = await (await SharedPreferences.getInstance()).setString(
      key,
      currency.code,
    );
    if (!saved) throw StateError('Não foi possível salvar a moeda padrão.');
  }
}
