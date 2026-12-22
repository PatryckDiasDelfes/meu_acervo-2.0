import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';

import '../../../guest_library/data/inventory.dart';
import '../../../guest_library/presentation/controllers/inventory_controller.dart';
import '../../../guest_library/presentation/widgets/inventory_fields.dart';
import '../controllers/account_inventory.dart';

class InventoryRecordPage extends StatefulWidget {
  const InventoryRecordPage(this.record, this.data, {super.key, this.onEdit});
  final InventoryRecord record;
  final Map<String, dynamic> data;
  final Future<bool> Function()? onEdit;
  @override
  State<InventoryRecordPage> createState() => _InventoryRecordPageState();
}

class _InventoryRecordPageState extends State<InventoryRecordPage> {
  late final editor = InventoryEditor(Inventory.fromJson(widget.data));
  late String condition = widget.data['condition'];
  final form = GlobalKey<FormState>();
  bool busy = false;
  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = editor.validate();
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    setState(() => busy = true);
    try {
      await widget.record.save(editor.result, condition);
      if (mounted) Navigator.pop(context);
    } on LibraryFailure catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Histórico do exemplar')),
      body: AbsorbPointer(
        absorbing: busy,
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                widget.data['title'],
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: condition,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Conservação'),
                onChanged: (v) => condition = v.trim(),
              ),
              if (widget.onEdit != null)
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final saved = await widget.onEdit!();
                          if (!context.mounted) return;
                          if (saved) Navigator.pop(context);
                        },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar cadastro completo'),
                ),
              InventoryFields(editor),
              FilledButton(
                onPressed: busy ? null : save,
                child: const Text('Registrar atualização'),
              ),
              if ((widget.data['history'] as List? ?? const []).isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Histórico importado do acervo local',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final item in widget.data['history'] as List)
                  if (item is String && item.trim().isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.history),
                      dense: true,
                      title: Text(item),
                    ),
              ],
              for (final row in widget.data['events'])
                ListTile(
                  title: Text(
                    '${row["day"].toString().split("T").first} · ${row["condition"]}',
                  ),
                  subtitle: Text(
                    '${row["origin"]} ${row["date"] ?? ""}\nPago R\$ ${row["paid_value"]} · Avaliado R\$ ${row["avg_value"]}',
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
