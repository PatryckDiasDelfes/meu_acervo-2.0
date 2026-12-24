import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/inventory_controller.dart';
import 'package:meu_acervo/features/guest_library/presentation/widgets/inventory_fields.dart';
import 'package:meu_acervo/features/guest_library/presentation/widgets/inventory_money_field.dart';
import 'package:meu_acervo/features/settings/presentation/widgets/book_currency_settings_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'interpreta sequência de dígitos como centavos sem perder entrada decimal explícita',
    () {
      expect(BookCurrency.brl.parse('8990'), 8990);
      expect(BookCurrency.brl.parse('89,90'), 8990);
      expect(
        BookCurrency.brl.formatNumber(BookCurrency.brl.parse('8990')!),
        '89,90',
      );
      expect(BookCurrency.brl.parse('899900'), 899900);
      expect(
        BookCurrency.brl.formatNumber(BookCurrency.brl.parse('899900')!),
        '8.999,00',
      );
    },
  );

  testWidgets('salva a moeda padrão e permite trocar a moeda por valor', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BookCurrencySettingsCard())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Real brasileiro (BRL)'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<BookCurrency>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dólar americano (USD)').last);
    await tester.pumpAndSettle();
    expect(find.text('Dólar americano (USD)'), findsOneWidget);

    final editor = InventoryEditor(const Inventory());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            child: ListView(
              children: [
                InventoryFields(editor, defaultPaid: true, defaultValue: true),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aquisição, valor e série'));
    await tester.pumpAndSettle();
    expect(editor.paidCurrency, BookCurrency.usd);
    expect(editor.valueCurrency, BookCurrency.usd);

    final paid = find.byType(InventoryMoneyField).first;
    final amount = find.descendant(
      of: paid,
      matching: find.byType(TextFormField),
    );
    await tester.enterText(amount, '1234.5');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('1,234.50'), findsOneWidget);
    expect(editor.result.paid, 123450);

    await tester.tap(
      find.descendant(
        of: paid,
        matching: find.byType(DropdownButton<BookCurrency>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('BRL').last);
    await tester.pumpAndSettle();
    expect(find.text('1.234,50'), findsOneWidget);
    expect(editor.result.paid, 123450);
    expect(editor.result.paidCurrency, BookCurrency.brl);
    expect(editor.result.valueCurrency, BookCurrency.usd);
  });
}
