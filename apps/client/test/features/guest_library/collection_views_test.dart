import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/collector.dart';
import 'package:meu_acervo/features/guest_library/presentation/pages/collector_page.dart';

void main() {
  testWidgets('estante virtual e resumo mensal em tela estreita', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final books = List.generate(
      30,
      (i) => GuestCopy(
        id: '$i',
        title: 'Título $i',
        author: 'Autora',
        location: 'Sala',
        inventory: const Inventory(date: '2026-12-12', paid: 100),
      ),
    );
    final c = Collector(books, (_) async {});
    await tester.pumpWidget(
      MaterialApp(home: CollectorPage(c, () async => null)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estante'));
    await tester.pumpAndSettle();
    expect(find.text('Título 0'), findsOneWidget);
    await tester.tap(find.text('Título 0'));
    await tester.pumpAndSettle();
    expect(find.text('Autora'), findsOneWidget);
    await tester.tapAt(const Offset(12, 12));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aquisições'));
    await tester.tap(find.text('Aquisições'));
    await tester.pumpAndSettle();
    expect(find.text('12/2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
