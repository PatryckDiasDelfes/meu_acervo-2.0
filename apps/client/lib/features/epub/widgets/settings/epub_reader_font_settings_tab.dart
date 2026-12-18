import 'package:material_ui/material_ui.dart';

import 'epub_reader_slider_control.dart';

/// Aba de tipografia do leitor, sem dependência do estado da página.
class EpubReaderFontSettingsTab extends StatelessWidget {
  const EpubReaderFontSettingsTab({
    super.key,
    required this.fontFamilies,
    required this.selectedFontFamily,
    required this.fontSize,
    required this.lineHeight,
    required this.paragraphSpacing,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onFontFamilyChanged,
    required this.onFontSizePreview,
    required this.onFontSizeChanged,
    required this.onLineHeightPreview,
    required this.onLineHeightChanged,
    required this.onParagraphSpacingPreview,
    required this.onParagraphSpacingChanged,
  });

  final Map<String, String> fontFamilies;
  final String selectedFontFamily;
  final int fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final Color backgroundColor;
  final Color foregroundColor;
  final ValueChanged<String> onFontFamilyChanged;
  final ValueChanged<int> onFontSizePreview;
  final ValueChanged<int> onFontSizeChanged;
  final ValueChanged<double> onLineHeightPreview;
  final ValueChanged<double> onLineHeightChanged;
  final ValueChanged<double> onParagraphSpacingPreview;
  final ValueChanged<double> onParagraphSpacingChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Família tipográfica'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: fontFamilies.entries.map((entry) {
            final name = entry.key;
            return ChoiceChip(
              label: Text(
                'Aa  $name',
                style: TextStyle(fontFamily: entry.value),
              ),
              selected: selectedFontFamily == name,
              onSelected: (_) => onFontFamilyChanged(name),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        EpubReaderSliderControl(
          label: 'Tamanho da fonte',
          value: '$fontSize px',
          current: fontSize.toDouble(),
          min: 14,
          max: 40,
          divisions: 26,
          onChanged: (value) => onFontSizePreview(value.round()),
          onChangeEnd: (value) => onFontSizeChanged(value.round()),
        ),
        EpubReaderSliderControl(
          label: 'Espaçamento entre linhas',
          value: lineHeight.toStringAsFixed(1),
          current: lineHeight,
          min: 1,
          max: 2.5,
          divisions: 15,
          onChanged: onLineHeightPreview,
          onChangeEnd: onLineHeightChanged,
        ),
        EpubReaderSliderControl(
          label: 'Espaçamento entre parágrafos',
          value: '${paragraphSpacing.toStringAsFixed(1)} em',
          current: paragraphSpacing,
          min: 0,
          max: 3,
          divisions: 30,
          onChanged: onParagraphSpacingPreview,
          onChangeEnd: onParagraphSpacingChanged,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Prévia: ajuste a tipografia para encontrar uma leitura confortável.',
            style: TextStyle(
              color: foregroundColor,
              fontFamily: fontFamilies[selectedFontFamily],
              fontSize: fontSize.toDouble(),
              height: lineHeight,
            ),
          ),
        ),
      ],
    );
  }
}
