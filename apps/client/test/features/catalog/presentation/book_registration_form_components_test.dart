import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/catalog/presentation/widgets/book_registration_form_layout.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/book_registration_inventory_fields.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/book_registration_fields.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/book_registration_form_sections.dart';

void main() {
  testWidgets('shared registration layout renders the canonical page shell', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BookRegistrationFormLayout(
          title: 'Adicionar livro',
          body: Center(child: Text('Conteúdo canônico')),
        ),
      ),
    );

    expect(find.text('Adicionar livro'), findsOneWidget);
    expect(find.text('Conteúdo canônico'), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
  });

  testWidgets('shared inventory section exposes the same inventory fields', (
    tester,
  ) async {
    final source = TextEditingController();
    final paid = TextEditingController();
    final value = TextEditingController();
    final series = TextEditingController();
    final volume = TextEditingController();
    final total = TextEditingController();
    final history = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Form(
              child: BookRegistrationInventoryFields(
                source: source,
                paid: paid,
                value: value,
                series: series,
                volume: volume,
                total: total,
                history: history,
                dateLabel: 'Data da aquisição',
                onChooseDate: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aquisição, valor e série'));
    await tester.pumpAndSettle();

    for (final label in [
      'Origem da aquisição',
      'Data da aquisição',
      'Preço pago por exemplar (R\$)',
      'Avaliação por exemplar (R\$)',
      'Série',
      'Volume',
      'Total de volumes (opcional)',
      'Histórico de aquisição (uma entrada por linha)',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    source.dispose();
    paid.dispose();
    value.dispose();
    series.dispose();
    volume.dispose();
    total.dispose();
    history.dispose();
  });

  testWidgets('shared form sections enforce the visitor registration order', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BookRegistrationFormSections(
              top: const Text('top'),
              cover: const Text('cover'),
              beforeIdentity: const Text('before identity'),
              identity: const Text('identity'),
              quantity: const Text('quantity'),
              collection: const Text('collection'),
              condition: const Text('condition'),
              shelf: const Text('shelf'),
              inventory: const Text('inventory'),
              afterInventory: const Text('after inventory'),
              footer: const Text('footer'),
            ),
          ),
        ),
      ),
    );

    final labels = [
      'top',
      'cover',
      'before identity',
      'identity',
      'quantity',
      'collection',
      'condition',
      'shelf',
      'inventory',
      'after inventory',
      'footer',
    ];
    final positions = [
      for (final label in labels) tester.getTopLeft(find.text(label)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
  });

  testWidgets('shared quantity field applies the canonical quantity policy', (
    tester,
  ) async {
    var quantity = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            child: BookRegistrationQuantityField(
              initialValue: '1',
              onChanged: (value) => quantity = value,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '1001');
    expect(quantity, '1001');
    final form = tester.state<FormState>(find.byType(Form));
    expect(form.validate(), isFalse);
    await tester.pump();
    expect(
      find.text('Informe uma quantidade entre 1 e 1.000.'),
      findsOneWidget,
    );
  });
}
