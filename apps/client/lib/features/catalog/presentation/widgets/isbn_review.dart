import 'package:material_ui/material_ui.dart';

class IsbnReview extends StatelessWidget {
  const IsbnReview(this.fields, {super.key});
  final Map<String, TextEditingController> fields;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(fields.values),
    builder: (context, _) {
      final missing = fields.entries
          .where((entry) => entry.value.text.trim().isEmpty)
          .map((entry) => entry.key)
          .join(', ');
      return Card(
        child: ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: const Text('Confira os dados do ISBN'),
          subtitle: Text(
            missing.isEmpty
                ? 'Revise os campos e a capa antes de salvar.'
                : 'Falta informar: $missing. Confira a capa antes de salvar.',
          ),
        ),
      );
    },
  );
}
