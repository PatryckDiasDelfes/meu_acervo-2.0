import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_theme_resolver.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_font_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_layout_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_slider_control.dart';

import 'epub_reader_settings_bindings.dart';
import 'epub_reader_theme_settings_tab.dart';
import 'epub_reader_more_settings_tab.dart';
export 'epub_reader_settings_bindings.dart';

/// Folha independente das quatro áreas de personalização do leitor.
class EpubReaderSettingsSheet extends StatefulWidget {
  const EpubReaderSettingsSheet({super.key, required this.bindings});

  final EpubReaderSettingsBindings bindings;

  @override
  State<EpubReaderSettingsSheet> createState() =>
      _EpubReaderSettingsSheetState();
}

class _EpubReaderSettingsSheetState extends State<EpubReaderSettingsSheet> {
  final EpubReaderThemeResolver _themeResolver =
      const EpubReaderThemeResolver();

  Color get _backgroundColor => _themeResolver.backgroundColor(
    preferences: widget.bindings.preferences,
    systemBrightness: Theme.of(context).brightness,
  );

  Color get _foregroundColor => _themeResolver.foregroundColor(
    preferences: widget.bindings.preferences,
    systemBrightness: Theme.of(context).brightness,
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: StatefulBuilder(
      builder: (context, setSheetState) {
        Future<void> update(Future<void> Function() action) async {
          // Sliders change preferences synchronously. Profile dialogs finish
          // asynchronously. Rebuild once, at the point the state changes.
          final previous = widget.bindings.preferences;
          final pending = action();
          final immediate = !identical(previous, widget.bindings.preferences);
          if (immediate && context.mounted) setSheetState(() {});
          await pending;
          if (!immediate && context.mounted) setSheetState(() {});
        }

        void preview(EpubReaderPreferences next) {
          widget.bindings.previewPreferences(next);
          if (context.mounted) setSheetState(() {});
        }

        Widget fontTab() => EpubReaderFontSettingsTab(
          fontFamilies: widget.bindings.fontFamilies,
          selectedFontFamily: widget.bindings.fontFamily,
          fontSize: widget.bindings.preferences.fontSize,
          lineHeight: widget.bindings.preferences.lineHeight,
          paragraphSpacing: widget.bindings.preferences.paragraphSpacing,
          backgroundColor: _backgroundColor,
          foregroundColor: _foregroundColor,
          onFontFamilyChanged: (name) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                fontFamily: name,
                respectPublisherStyles: false,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onFontSizePreview: (value) => preview(
            widget.bindings.preferences.copyWith(
              fontSize: value,
              respectPublisherStyles: false,
              preset: EpubReaderPreset.custom,
            ),
          ),
          onFontSizeChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                fontSize: value,
                respectPublisherStyles: false,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onLineHeightPreview: (value) => preview(
            widget.bindings.preferences.copyWith(
              lineHeight: value,
              respectPublisherStyles: false,
              preset: EpubReaderPreset.custom,
            ),
          ),
          onLineHeightChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                lineHeight: value,
                respectPublisherStyles: false,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onParagraphSpacingPreview: (value) => preview(
            widget.bindings.preferences.copyWith(
              paragraphSpacing: value,
              respectPublisherStyles: false,
              preset: EpubReaderPreset.custom,
            ),
          ),
          onParagraphSpacingChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                paragraphSpacing: value,
                respectPublisherStyles: false,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
        );

        Widget layoutTab() => EpubReaderLayoutSettingsTab(
          readingTheme: widget.bindings.preferences.theme.name,
          useSystemTheme: widget.bindings.preferences.useSystemTheme,
          respectPublisherStyles:
              widget.bindings.preferences.respectPublisherStyles,
          flow: widget.bindings.preferences.flow,
          pageMargin: widget.bindings.preferences.pageMargin,
          verticalPageMargin: widget.bindings.preferences.verticalPageMargin,
          alignment: widget.bindings.preferences.alignment,
          orientationLock: widget.bindings.preferences.orientationLock,
          isWeb: widget.bindings.isWeb,
          onThemeChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                theme: EpubReaderTheme.values.byName(value),
              ),
            ),
          ),
          onUseSystemThemeChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(useSystemTheme: value),
            ),
          ),
          onRespectPublisherStylesChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                respectPublisherStyles: value,
              ),
            ),
          ),
          onFlowChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(flow: value),
            ),
          ),
          onPageMarginChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                pageMargin: value,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onVerticalPageMarginPreview: (value) => preview(
            widget.bindings.preferences.copyWith(
              verticalPageMargin: value,
              preset: EpubReaderPreset.custom,
            ),
          ),
          onVerticalPageMarginChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                verticalPageMargin: value,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onAlignmentChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                alignment: value,
                preset: EpubReaderPreset.custom,
              ),
            ),
          ),
          onOrientationLockChanged: (value) =>
              update(() => widget.bindings.setOrientationLock(value)),
        );

        return SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Personalizar leitura',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => update(widget.bindings.resetSettings),
                      child: const Text('Restaurar'),
                    ),
                  ],
                ),
              ),
              const TabBar(
                isScrollable: true,
                tabs: [
                  Tab(text: 'Fonte'),
                  Tab(text: 'Layout'),
                  Tab(text: 'Temas'),
                  Tab(text: 'Mais'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    fontTab(),
                    layoutTab(),
                    EpubReaderThemeSettingsTab(
                      bindings: widget.bindings,
                      update: update,
                    ),
                    EpubReaderMoreSettingsTab(
                      bindings: widget.bindings,
                      update: update,
                      preview: preview,
                    ),
                  ],
                ),
              ),
              if (widget.bindings.supportsAndroidReaderControls)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.brightness_6_outlined),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text('Brilho durante a leitura'),
                            ),
                            Text(
                              '${(widget.bindings.preferences.screenBrightness * 100).round()}%',
                            ),
                          ],
                        ),
                        EpubReaderSliderControl(
                          label: 'Nível',
                          value:
                              '${(widget.bindings.preferences.screenBrightness * 100).round()}%',
                          current: widget.bindings.preferences.screenBrightness,
                          min: 0,
                          max: 1,
                          divisions: 20,
                          onChanged: (value) {
                            widget.bindings.previewApplicationBrightness(value);
                            if (context.mounted) setSheetState(() {});
                          },
                          onChangeEnd: (value) => update(
                            () =>
                                widget.bindings.setApplicationBrightness(value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
