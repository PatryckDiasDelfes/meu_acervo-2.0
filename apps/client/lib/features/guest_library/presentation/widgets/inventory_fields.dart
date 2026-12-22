import 'package:material_ui/material_ui.dart';

import '../../data/inventory.dart';
import '../controllers/inventory_controller.dart';
import '../../../catalog/presentation/widgets/book_registration_inventory_fields.dart';

class InventoryFields extends StatefulWidget {
  const InventoryFields(this.editor, {super.key});
  final InventoryEditor editor;

  @override
  State<InventoryFields> createState() => _InventoryFieldsState();
}

class _InventoryFieldsState extends State<InventoryFields> {
  late final TextEditingController _source;
  late final TextEditingController _paid;
  late final TextEditingController _value;
  late final TextEditingController _series;
  late final TextEditingController _volume;
  late final TextEditingController _total;
  late String _date;

  @override
  void initState() {
    super.initState();
    final editor = widget.editor;
    _source = TextEditingController(text: editor.source);
    _paid = TextEditingController(
      text: editor.paid == 0 ? '' : reais(editor.paid).substring(3),
    );
    _value = TextEditingController(
      text: editor.value == 0 ? '' : reais(editor.value).substring(3),
    );
    _series = TextEditingController(text: editor.series);
    _volume = TextEditingController(
      text: editor.volume == 0 ? '' : '${editor.volume}',
    );
    _total = TextEditingController(
      text: editor.total == 0 ? '' : '${editor.total}',
    );
    _date = editor.date;
  }

  @override
  void didUpdateWidget(covariant InventoryFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.editor, widget.editor)) return;
    final editor = widget.editor;
    _source.text = editor.source;
    _paid.text = editor.paid == 0 ? '' : reais(editor.paid).substring(3);
    _value.text = editor.value == 0 ? '' : reais(editor.value).substring(3);
    _series.text = editor.series;
    _volume.text = editor.volume == 0 ? '' : '${editor.volume}';
    _total.text = editor.total == 0 ? '' : '${editor.total}';
    _date = editor.date;
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final parsed = DateTime.tryParse(_date);
    final minimum = DateTime(1800);
    final initial = parsed == null || parsed.isAfter(now)
        ? now
        : parsed.isBefore(minimum)
        ? minimum
        : parsed;
    final picked = await showDatePicker(
      context: context,
      firstDate: minimum,
      lastDate: now,
      initialDate: initial,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _date = picked.toIso8601String().split('T').first;
      widget.editor.date = _date;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _source,
      _paid,
      _value,
      _series,
      _volume,
      _total,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BookRegistrationInventoryFields(
    source: _source,
    paid: _paid,
    value: _value,
    series: _series,
    volume: _volume,
    total: _total,
    dateLabel: _date.isEmpty ? 'Data da aquisição' : _date,
    onChooseDate: _chooseDate,
    onSourceChanged: (value) => widget.editor.source = value.trim(),
    onPaidChanged: (value) => widget.editor.paid = cents(value) ?? 0,
    onValueChanged: (value) => widget.editor.value = cents(value) ?? 0,
    onSeriesChanged: (value) => widget.editor.series = value.trim(),
    onVolumeChanged: (value) => widget.editor.volume = int.tryParse(value) ?? 0,
    onTotalChanged: (value) => widget.editor.total = int.tryParse(value) ?? 0,
  );
}
