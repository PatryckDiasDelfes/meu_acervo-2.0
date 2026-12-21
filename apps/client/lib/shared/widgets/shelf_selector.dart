import 'package:material_ui/material_ui.dart';

class ShelfSelector extends StatelessWidget {
  const ShelfSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.loading = false,
    this.label = 'Estante',
  });
  final Map<String, String> options;
  final String value, label;
  final ValueChanged<String>? onChanged;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final selected = options[value]?.trim().isNotEmpty == true ? value : '';
    final empty = !options.entries.any(
      (e) => e.key.isNotEmpty && e.value.trim().isNotEmpty,
    );
    return DropdownButtonFormField<String>(
      key: ValueKey(selected),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: loading
            ? 'Carregando estantes…'
            : empty
            ? 'Crie estantes em Organizar.'
            : null,
      ),
      items: [
        const DropdownMenuItem(value: '', child: Text('Sem estante')),
        for (final entry in options.entries)
          if (entry.key.isNotEmpty && entry.value.trim().isNotEmpty)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
      ],
      onChanged: loading || empty || onChanged == null
          ? null
          : (v) => onChanged!(v ?? ''),
    );
  }
}
