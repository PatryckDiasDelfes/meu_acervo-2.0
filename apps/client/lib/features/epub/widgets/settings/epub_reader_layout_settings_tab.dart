import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

import 'epub_reader_slider_control.dart';

/// Aba de layout e apresentação da página do leitor EPUB.
class EpubReaderLayoutSettingsTab extends StatelessWidget {
  const EpubReaderLayoutSettingsTab({
    super.key,
    required this.readingTheme,
    required this.useSystemTheme,
    required this.respectPublisherStyles,
    required this.flow,
    required this.pageMargin,
    required this.verticalPageMargin,
    required this.alignment,
    required this.orientationLock,
    required this.isWeb,
    required this.onThemeChanged,
    required this.onUseSystemThemeChanged,
    required this.onRespectPublisherStylesChanged,
    required this.onFlowChanged,
    required this.onPageMarginChanged,
    required this.onVerticalPageMarginPreview,
    required this.onVerticalPageMarginChanged,
    required this.onAlignmentChanged,
    required this.onOrientationLockChanged,
  });

  final String readingTheme;
  final bool useSystemTheme;
  final bool respectPublisherStyles;
  final EpubReaderFlow flow;
  final double pageMargin;
  final double verticalPageMargin;
  final EpubReaderAlignment alignment;
  final EpubReaderOrientationLock orientationLock;
  final bool isWeb;
  final ValueChanged<String> onThemeChanged;
  final ValueChanged<bool> onUseSystemThemeChanged;
  final ValueChanged<bool> onRespectPublisherStylesChanged;
  final ValueChanged<EpubReaderFlow> onFlowChanged;
  final ValueChanged<double> onPageMarginChanged;
  final ValueChanged<double> onVerticalPageMarginPreview;
  final ValueChanged<double> onVerticalPageMarginChanged;
  final ValueChanged<EpubReaderAlignment> onAlignmentChanged;
  final ValueChanged<EpubReaderOrientationLock> onOrientationLockChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Cor da página'),
        Wrap(
          spacing: 8,
          children: [
            _themeChoice(
              'Branco',
              'light',
              const Color(0xFFFAF8F1),
              const Color(0xFF292821),
            ),
            _themeChoice(
              'Creme / Sépia',
              'sepia',
              const Color(0xFFF1E6CE),
              const Color(0xFF493B2B),
            ),
            _themeChoice(
              'Verde-claro',
              'green',
              const Color(0xFFEAF0E2),
              const Color(0xFF293629),
            ),
            _themeChoice(
              'Preto',
              'dark',
              const Color(0xFF171717),
              const Color(0xFFE8E5DE),
            ),
            _themeChoice(
              'AMOLED',
              'amoled',
              const Color(0xFF000000),
              const Color(0xFFF4F4F4),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Acompanhar tema do sistema'),
          value: useSystemTheme,
          onChanged: onUseSystemThemeChanged,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Respeitar a formatação original do EPUB'),
          subtitle: const Text(
            'Mantém as fontes, margens e alinhamento definidos pelo editor do livro.',
          ),
          value: respectPublisherStyles,
          onChanged: onRespectPublisherStylesChanged,
        ),
        const Divider(),
        const Text('Modo de leitura'),
        SegmentedButton<EpubReaderFlow>(
          segments: const [
            ButtonSegment(
              value: EpubReaderFlow.paginated,
              icon: Icon(Icons.menu_book),
              label: Text('Páginas'),
            ),
            ButtonSegment(
              value: EpubReaderFlow.scrolled,
              icon: Icon(Icons.swap_vert),
              label: Text('Rolagem'),
            ),
          ],
          selected: {flow},
          onSelectionChanged: (values) => onFlowChanged(values.first),
        ),
        if (flow == EpubReaderFlow.scrolled)
          const Text(
            'A navegação por capítulos pode apresentar limitações nesta engine durante a rolagem contínua.',
          ),
        const SizedBox(height: 12),
        const Text('Margens'),
        SegmentedButton<double>(
          segments: const [
            ButtonSegment(value: 4, label: Text('Pequenas')),
            ButtonSegment(value: 12, label: Text('Médias')),
            ButtonSegment(value: 24, label: Text('Grandes')),
          ],
          selected: {
            pageMargin < 8
                ? 4.0
                : pageMargin < 18
                ? 12.0
                : 24.0,
          },
          onSelectionChanged: (values) => onPageMarginChanged(values.first),
        ),
        const SizedBox(height: 12),
        EpubReaderSliderControl(
          label: 'Margens verticais',
          value: '${verticalPageMargin.round()} px',
          current: verticalPageMargin,
          min: 0,
          max: 32,
          divisions: 16,
          onChanged: onVerticalPageMarginPreview,
          onChangeEnd: onVerticalPageMarginChanged,
        ),
        const SizedBox(height: 12),
        const Text('Alinhamento'),
        SegmentedButton<EpubReaderAlignment>(
          segments: const [
            ButtonSegment(
              value: EpubReaderAlignment.left,
              icon: Icon(Icons.format_align_left),
              label: Text('Esquerda'),
            ),
            ButtonSegment(
              value: EpubReaderAlignment.justify,
              icon: Icon(Icons.format_align_justify),
              label: Text('Justificado'),
            ),
          ],
          selected: {alignment},
          onSelectionChanged: (values) => onAlignmentChanged(values.first),
        ),
        const SizedBox(height: 12),
        const Text('Orientação da tela'),
        SegmentedButton<EpubReaderOrientationLock>(
          segments: const [
            ButtonSegment(
              value: EpubReaderOrientationLock.system,
              label: Text('Sistema'),
            ),
            ButtonSegment(
              value: EpubReaderOrientationLock.current,
              label: Text('Travar atual'),
            ),
          ],
          selected: {orientationLock},
          onSelectionChanged: isWeb
              ? null
              : (values) => onOrientationLockChanged(values.first),
        ),
        if (isWeb)
          const Text(
            'O bloqueio de orientação depende do suporte do navegador e não está disponível nesta versão Web.',
          ),
      ],
    );
  }

  Widget _themeChoice(
    String label,
    String value,
    Color background,
    Color foreground,
  ) {
    return ChoiceChip(
      selected: readingTheme == value,
      avatar: CircleAvatar(
        backgroundColor: background,
        child: Icon(Icons.text_fields, size: 14, color: foreground),
      ),
      label: Text(label),
      onSelected: (_) => onThemeChanged(value),
    );
  }
}
