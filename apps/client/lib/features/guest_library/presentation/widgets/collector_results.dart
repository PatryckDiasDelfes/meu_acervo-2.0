import 'package:material_ui/material_ui.dart';

import '../../application/controllers/collector_controller.dart';
import '../../data/guest_library.dart';
import 'collection_views.dart';

class CollectorResults extends StatelessWidget {
  const CollectorResults({
    super.key,
    required this.mode,
    required this.visible,
    required this.wishes,
    required this.c,
    required this.review,
    required this.reorder,
    required this.removeWish,
    required this.check,
    required this.annotate,
  });
  final String mode;
  final List<GuestCopy> visible;
  final List<String> wishes;
  final CollectorController c;
  final Widget? review;
  final void Function(int, int) reorder;
  final ValueChanged<int> removeWish;
  final void Function(GuestCopy, bool?) check;
  final ValueChanged<GuestCopy> annotate;

  @override
  Widget build(BuildContext context) => mode == 'Desejos' && wishes.isEmpty
      ? const Center(child: Text('Use o menu para adicionar um desejo.'))
      : mode != 'Desejos' && visible.isEmpty
      ? const Center(child: Text('Nenhum exemplar neste filtro.'))
      : mode == 'Estante'
      ? VirtualShelf(visible, c)
      : mode == 'Aquisições'
      ? review ?? const SizedBox.shrink()
      : mode == 'Minha ordem'
      ? ReorderableListView.builder(
          itemCount: visible.length,
          onReorderItem: reorder,
          itemBuilder: (_, i) => ListTile(
            key: ValueKey(visible[i].id),
            leading: Text('${i + 1}'),
            title: Text(visible[i].title),
            subtitle: Text(visible[i].location),
            trailing: ReorderableDragStartListener(
              index: i,
              child: const Icon(Icons.drag_handle),
            ),
          ),
        )
      : mode == 'Desejos'
      ? ListView.builder(
          itemCount: wishes.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(wishes[i]),
            subtitle: Text(
              c.index.containsKey(barcode(wishes[i]))
                  ? 'Já cadastrado'
                  : 'Na lista de desejos',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => removeWish(i),
            ),
          ),
        )
      : ListView.builder(
          itemCount: visible.length,
          itemBuilder: (_, i) {
            final b = visible[i];
            return ListTile(
              leading: Checkbox(
                value: c.checked(b),
                onChanged: (v) => check(b, v),
              ),
              title: Text(b.title),
              subtitle: Text(
                [
                  b.author,
                  b.location,
                  c.position(b),
                  c.tag(b),
                  b.inventory.date,
                ].where((e) => e.isNotEmpty).join(' • '),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => annotate(b),
            );
          },
        );
}
