import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';

class PageNumberDialog extends StatefulWidget {
  const PageNumberDialog({
    super.key,
    required this.title,
    required this.initial,
    required this.hint,
    required this.manual,
    required this.dailyTotal,
  });

  final String title;
  final int initial;
  final String hint;
  final bool manual;
  final bool dailyTotal;

  @override
  State<PageNumberDialog> createState() => _PageNumberDialogState();
}

class _PageNumberDialogState extends State<PageNumberDialog> {
  final _form = GlobalKey<FormState>();
  late bool _dailyTotal = widget.dailyTotal;
  late final _number = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.manual)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Total do dia'),
              subtitle: Text(
                _dailyTotal
                    ? 'Inclui as páginas que o app já contou.'
                    : 'Some apenas páginas que o app ainda não contou.',
              ),
              value: _dailyTotal,
              onChanged: (v) => setState(() => _dailyTotal = v),
            ),
          TextFormField(
            controller: _number,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Páginas',
              helperText: widget.hint,
              helperMaxLines: 3,
            ),
            validator: (value) {
              final n = int.tryParse(value ?? '');
              return n == null || n < 0 || n > 1000000
                  ? 'Informe uma quantidade válida.'
                  : null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, (
              pages: int.parse(_number.text),
              dailyTotal: _dailyTotal,
            ));
          }
        },
        child: const Text('Salvar'),
      ),
    ],
  );
}

class RangeDialog extends StatefulWidget {
  const RangeDialog({super.key, required this.chapters});
  final List<ReadingChapter> chapters;

  @override
  State<RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<RangeDialog> {
  int _start = 0;
  late int _end = widget.chapters.length - 1;
  bool _read = true;

  Widget _field(String label, int index, ValueChanged<int> change) =>
      DropdownButtonFormField<int>(
        initialValue: index,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (var i = 0; i < widget.chapters.length; i++)
            DropdownMenuItem(value: i, child: Text(widget.chapters[i].label)),
        ],
        onChanged: (v) {
          if (v != null) setState(() => change(v));
        },
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Marcar intervalo de capítulos'),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field('Início', _start, (v) => _start = v),
          const SizedBox(height: 10),
          _field('Fim', _end, (v) => _end = v),
          SwitchListTile(
            title: Text(_read ? 'Marcar como lidos' : 'Desmarcar capítulos'),
            value: _read,
            onChanged: (v) => setState(() => _read = v),
          ),
          if (_start > _end) const Text('Selecione o início antes do fim.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _start > _end
            ? null
            : () => Navigator.pop(context, (
                firstChapterId: widget.chapters[_start].id,
                lastChapterId: widget.chapters[_end].id,
                read: _read,
              )),
        child: const Text('Aplicar intervalo'),
      ),
    ],
  );
}
