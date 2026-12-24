import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';

import '../../domain/library_list_appearance.dart';

class LibraryListAppearanceDialog extends StatefulWidget {
  const LibraryListAppearanceDialog({
    super.key,
    required this.initial,
    required this.save,
  });

  final LibraryListAppearance initial;
  final Future<void> Function(LibraryListAppearance) save;

  @override
  State<LibraryListAppearanceDialog> createState() =>
      _LibraryListAppearanceDialogState();
}

class _LibraryListAppearanceDialogState
    extends State<LibraryListAppearanceDialog> {
  late LibraryListAppearance _draft = widget.initial;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.save(_draft);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Aparência da lista'),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Ajustes da visualização em lista deste acervo.'),
            Wrap(
              spacing: 8,
              children: [
                for (final detailed in [false, true])
                  ChoiceChip(
                    label: Text(detailed ? 'Detalhada' : 'Compacta'),
                    selected: _draft.detailed == detailed,
                    onSelected: _saving
                        ? null
                        : (_) => setState(() {
                            _draft = LibraryListAppearance(
                              detailed: detailed,
                              fields: _draft.fields,
                            );
                          }),
                  ),
              ],
            ),
            for (final field in LibraryListField.values)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(field.label),
                value: _draft.fields.contains(field),
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                        _draft = _draft.toggle(field, value == true);
                      }),
              ),
            const Divider(),
            Semantics(header: true, child: const Text('Prévia')),
            LibraryBookCard(
              title: 'O jardim das histórias',
              subtitle: _draft.caption(
                author: 'Ana Silva',
                shelves: const ['Ficção'],
                copies: 2,
                readingStatus: 'Lido',
                rating: 4,
              ),
              cover: SizedBox(
                width: libraryListCoverWidth(_draft.detailed),
                height:
                    libraryListCoverWidth(_draft.detailed) *
                    bookCoverHeightFactor,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: const Icon(Icons.menu_book_outlined),
                ),
              ),
              open: null,
              grid: false,
              detailed: _draft.detailed,
            ),
            if (_failed)
              Semantics(
                liveRegion: true,
                child: const Text('Não foi possível salvar. Tente novamente.'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => setState(() => _draft = const LibraryListAppearance()),
          child: const Text('Restaurar padrão'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}
