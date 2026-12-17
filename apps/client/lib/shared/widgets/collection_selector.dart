import 'package:material_ui/material_ui.dart';

class CollectionSelector extends StatelessWidget {
  const CollectionSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.label = 'Acervo',
    this.busy = false,
  });
  final Map<String, String> options;
  final String value, label;
  final ValueChanged<String> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey((value, busy)),
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final entry in options.entries)
        DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: busy
        ? null
        : (v) {
            if (v != null && v != value) onChanged(v);
          },
  );
}
