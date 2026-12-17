import 'package:material_ui/material_ui.dart';

/// Controle deslizante reutilizável para os ajustes do leitor EPUB.
///
/// Quando [onChangeEnd] é informado, o valor visual acompanha o dedo, mas a
/// operação custosa (persistência/reflow da engine) só ocorre ao soltar.
class EpubReaderSliderControl extends StatefulWidget {
  const EpubReaderSliderControl({
    super.key,
    required this.label,
    required this.value,
    required this.current,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onChangeEnd,
  });

  final String label;
  final String value;
  final double current;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  State<EpubReaderSliderControl> createState() =>
      _EpubReaderSliderControlState();
}

class _EpubReaderSliderControlState extends State<EpubReaderSliderControl> {
  late double _draftValue = widget.current.clamp(widget.min, widget.max);

  @override
  void didUpdateWidget(covariant EpubReaderSliderControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max) {
      _draftValue = widget.current.clamp(widget.min, widget.max);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [Text(widget.label), Text(widget.value)],
        ),
        Semantics(
          label: widget.label,
          child: Slider(
            value: _draftValue,
            min: widget.min,
            max: widget.max,
            divisions: widget.divisions,
            semanticFormatterCallback: (_) => widget.value,
            onChanged: (value) {
              setState(() => _draftValue = value);
              if (widget.onChangeEnd == null) widget.onChanged(value);
            },
            onChangeEnd: widget.onChangeEnd,
          ),
        ),
      ],
    );
  }
}
