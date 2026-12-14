import 'package:material_ui/material_ui.dart';

class ShelfSelector extends StatelessWidget {
  const ShelfSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.loading = false,
  });
  final Map<String, String> options;
  final String value;
  final ValueChanged<String>? onChanged;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final selected = options.containsKey(value) ? value : '';
    return DropdownButtonFormField<String>(
      key: ValueKey(selected),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Estante',
        helperText: loading
            ? 'Carregando estantes…'
            : options.isEmpty
            ? 'Crie estantes em Organizar.'
            : null,
      ),
      items: [
        const DropdownMenuItem(value: '', child: Text('Sem estante')),
        for (final entry in options.entries)
          if (entry.key.isNotEmpty)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
      ],
      onChanged: loading || options.isEmpty || onChanged == null
          ? null
          : (v) => onChanged!(v ?? ''),
    );
  }
}
