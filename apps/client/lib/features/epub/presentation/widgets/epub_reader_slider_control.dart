import 'package:material_ui/material_ui.dart';

/// Controle deslizante reutilizável para os ajustes do leitor EPUB.
class EpubReaderSliderControl extends StatelessWidget {
  const EpubReaderSliderControl({
    super.key,
    required this.label,
    required this.value,
    required this.current,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String value;
  final double current;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [Text(label), Text(value)],
        ),
        Semantics(
          label: label,
          child: Slider(
            value: current.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            semanticFormatterCallback: (_) => value,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
