import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_theme_resolver.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_font_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_layout_settings_tab.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_slider_control.dart';

/// Contrato de entrada da folha de configurações.
///
/// Os getters consultam o estado atual da página a cada reconstrução. Assim,
/// a folha não mantém uma cópia desatualizada das preferências do leitor.
class EpubReaderSettingsBindings {
  const EpubReaderSettingsBindings({
    required this.readPreferences,
    required this.readProfiles,
    required this.hasAccountDefaults,
    required this.fontFamilies,
    required this.readFontFamily,
    required this.supportsAndroidReaderControls,
    required this.isWeb,
Warning: Package resolution error when reading "analysis_options.yaml" file for "test/features/epub/epub_reader_preferences_test.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/meu_acervo-2.0/meu_acervo-2.0/apps/client/analysis_options.yaml".
    required this.readFailed,
    required this.readIsSpeaking,
    required this.readIsPaused,
    required this.updatePreferences,
    required this.saveReadingProfile,
    required this.renameReadingProfile,
    required this.deleteReadingProfile,
    required this.saveAccountDefaults,
    required this.applyAccountDefaults,
    required this.setOrientationLock,
    required this.chooseTtsVoice,
    required this.pauseTts,
    required this.resumeTts,
    required this.startOrStopTts,
    required this.setApplicationBrightness,
    required this.resetSettings,
  });

  final EpubReaderPreferences Function() readPreferences;
  final Map<String, String> Function() readProfiles;
  final bool Function() hasAccountDefaults;
  final Map<String, String> fontFamilies;
  final String Function() readFontFamily;
  final bool supportsAndroidReaderControls;
  final bool isWeb;
  final bool Function() readFailed;
  final bool Function() readIsSpeaking;
  final bool Function() readIsPaused;
  final Future<void> Function(EpubReaderPreferences) updatePreferences;
  final Future<void> Function() saveReadingProfile;
  final Future<void> Function(String) renameReadingProfile;
  final Future<void> Function(String) deleteReadingProfile;
  final Future<void> Function() saveAccountDefaults;
  final Future<void> Function() applyAccountDefaults;
  final Future<void> Function(EpubReaderOrientationLock) setOrientationLock;
  final Future<void> Function() chooseTtsVoice;
  final Future<void> Function() pauseTts;
  final Future<void> Function() resumeTts;
  final Future<void> Function() startOrStopTts;
  final Future<void> Function(double) setApplicationBrightness;
  final Future<void> Function() resetSettings;

  EpubReaderPreferences get preferences => readPreferences();
  Map<String, String> get profiles => readProfiles();
  String get fontFamily => readFontFamily();
  bool get hasSavedAccountDefaults => hasAccountDefaults();
  bool get failed => readFailed();
  bool get isSpeaking => readIsSpeaking();
  bool get isPaused => readIsPaused();
}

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
          // A ação atualiza as preferências locais antes da primeira espera.
          // Reconstrói imediatamente para que o slider acompanhe o dedo sem
          // aguardar o término da gravação assíncrona no armazenamento.
          final pending = action();
          if (context.mounted) setSheetState(() {});
          await pending;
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
          onFontSizeChanged: (value) => update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.copyWith(
                fontSize: value,
                respectPublisherStyles: false,
                preset: EpubReaderPreset.custom,
              ),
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

        Widget themesTab() => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Temas predefinidos'),
            for (final item in [
              (
                EpubReaderPreset.compact,
                'Compacto',
                'Texto menor e leitura mais densa',
              ),
              (
                EpubReaderPreset.standard,
                'Padrão',
                'Equilíbrio entre tamanho e espaçamento',
              ),
              (EpubReaderPreset.large, 'Grande', 'Texto maior e mais espaçado'),
              (
                EpubReaderPreset.lowVision,
                'Baixa visão',
                'Fonte ampliada e contraste escuro',
              ),
            ])
              Card(
                child: ListTile(
                  leading: Icon(
                    widget.bindings.preferences.preset == item.$1
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  title: Text(item.$2),
                  subtitle: Text(item.$3),
                  onTap: () => update(
                    () => widget.bindings.updatePreferences(
                      widget.bindings.preferences.applyPreset(item.$1),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                final name = await _askThemeName();
                if (name == null || name.trim().isEmpty) return;
                if (_hasDuplicateThemeName(name)) {
                  _showThemeNameConflict();
                  return;
                }
                final theme = EpubReaderCustomTheme(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  name: name.trim(),
                  preferences: widget.bindings.preferences.copyWith(
                    customThemes: const [],
                  ),
                );
                await update(
                  () => widget.bindings.updatePreferences(
                    widget.bindings.preferences.copyWith(
                      customThemes: [
                        ...widget.bindings.preferences.customThemes,
                        theme,
                      ],
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Salvar configuração como tema'),
            ),
            if (widget.bindings.preferences.customThemes.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Meus temas'),
              for (final theme in widget.bindings.preferences.customThemes)
                Card(
                  child: ListTile(
                    title: Text(theme.name),
                    subtitle: Text(
                      '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
                    ),
                    onTap: () => update(
                      () => widget.bindings.updatePreferences(
                        theme.preferences.copyWith(
                          customThemes:
                              widget.bindings.preferences.customThemes,
                        ),
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'rename') {
                          final name = await _askThemeName(
                            initialValue: theme.name,
                          );
                          if (name == null || name.trim().isEmpty) return;
                          if (_hasDuplicateThemeName(
                            name,
                            excludingId: theme.id,
                          )) {
                            _showThemeNameConflict();
                            return;
                          }
                          final items = widget.bindings.preferences.customThemes
                              .map(
                                (t) => t.id == theme.id
                                    ? EpubReaderCustomTheme(
                                        id: t.id,
                                        name: name.trim(),
                                        preferences: t.preferences,
                                      )
                                    : t,
                              )
                              .toList();
                          await update(
                            () => widget.bindings.updatePreferences(
                              widget.bindings.preferences.copyWith(
                                customThemes: items,
                              ),
                            ),
                          );
                        } else if (action == 'delete') {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Excluir tema?'),
                              content: Text(
                                'O tema "${theme.name}" será removido.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, false),
                                  child: const Text('Cancelar'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, true),
                                  child: const Text('Excluir'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true || !mounted) return;
                          await update(
                            () => widget.bindings.updatePreferences(
                              widget.bindings.preferences.copyWith(
                                customThemes: widget
                                    .bindings
                                    .preferences
                                    .customThemes
                                    .where((t) => t.id != theme.id)
                                    .toList(),
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Renomear')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            const Text('Perfis de leitura'),
            for (final (name, appearance) in [
              (
                'Leitura noturna',
                const EpubReaderPreferences(theme: EpubReaderTheme.dark),
              ),
              (
                'Texto ampliado',
                EpubReaderPreferences.presetFor(EpubReaderPreset.large),
              ),
              (
                'Leitura rápida',
                EpubReaderPreferences.presetFor(EpubReaderPreset.compact),
              ),
            ])
              ListTile(
                leading: const Icon(Icons.book_outlined),
                title: Text(name),
                onTap: () => update(
                  () => widget.bindings.updatePreferences(
                    widget.bindings.preferences.withReadingAppearance(
                      appearance,
                    ),
                  ),
                ),
              ),
            for (final entry in widget.bindings.profiles.entries)
              ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(entry.key),
                onTap: () => update(
                  () => widget.bindings.updatePreferences(
                    widget.bindings.preferences.withReadingAppearance(
                      EpubReaderPreferences.decode(entry.value),
                    ),
                  ),
                ),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Opções do perfil ${entry.key}',
                  onSelected: (action) async {
                    if (action == 'rename') {
                      await update(
                        () => widget.bindings.renameReadingProfile(entry.key),
                      );
                    } else if (action == 'delete') {
                      await update(
                        () => widget.bindings.deleteReadingProfile(entry.key),
                      );
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renomear')),
                    PopupMenuItem(value: 'delete', child: Text('Excluir')),
                  ],
                ),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Salvar ajustes como perfil'),
              onTap: () => update(widget.bindings.saveReadingProfile),
            ),
          ],
        );

        Widget moreTab() => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Preferências de leitura'),
              subtitle: Text(
                'Os ajustes são salvos neste livro. O padrão da conta é usado em livros sem ajustes próprios.',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.save_outlined),
              title: const Text('Salvar como padrão da conta'),
              onTap: () => update(widget.bindings.saveAccountDefaults),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.settings_backup_restore),
              title: const Text('Aplicar padrão da conta neste livro'),
              enabled: widget.bindings.hasSavedAccountDefaults,
              onTap: () => update(widget.bindings.applyAccountDefaults),
            ),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Régua de leitura'),
              subtitle: const Text(
                'Sobreposição visual disponível apenas no Android nesta versão.',
              ),
              value:
                  widget.bindings.preferences.rulerEnabled &&
                  widget.bindings.supportsAndroidReaderControls,
              onChanged: !widget.bindings.supportsAndroidReaderControls
                  ? null
                  : (v) => update(
                      () => widget.bindings.updatePreferences(
                        widget.bindings.preferences.copyWith(rulerEnabled: v),
                      ),
                    ),
            ),
            if (widget.bindings.supportsAndroidReaderControls &&
                widget.bindings.preferences.rulerEnabled) ...[
              const SizedBox(height: 8),
              const Text('Cor da régua'),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in const [
                    ('Amarelo', '#F5D76E'),
                    ('Verde', '#A5D6A7'),
                    ('Azul', '#90CAF9'),
                    ('Rosa', '#F48FB1'),
                  ])
                    ChoiceChip(
                      label: Text(option.$1),
                      selected:
                          widget.bindings.preferences.rulerColor == option.$2,
                      onSelected: (_) => update(
                        () => widget.bindings.updatePreferences(
                          widget.bindings.preferences.copyWith(
                            rulerColor: option.$2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              EpubReaderSliderControl(
                label: 'Opacidade da régua',
                value:
                    '${(widget.bindings.preferences.rulerOpacity * 100).round()}%',
                current: widget.bindings.preferences.rulerOpacity,
                min: 0.05,
                max: 0.8,
                divisions: 15,
                onChanged: (v) => update(
                  () => widget.bindings.updatePreferences(
                    widget.bindings.preferences.copyWith(rulerOpacity: v),
                  ),
                ),
              ),
              EpubReaderSliderControl(
                label: 'Altura da régua',
                value: '${widget.bindings.preferences.rulerHeight.round()} px',
                current: widget.bindings.preferences.rulerHeight,
                min: 20,
                max: 100,
                divisions: 16,
                onChanged: (v) => update(
                  () => widget.bindings.updatePreferences(
                    widget.bindings.preferences.copyWith(rulerHeight: v),
                  ),
                ),
              ),
            ],
            const Divider(),
            const Text('Progresso da leitura'),
            SegmentedButton<EpubReaderProgressDisplay>(
              segments: const [
                ButtonSegment(
                  value: EpubReaderProgressDisplay.location,
                  icon: Icon(Icons.percent),
                  label: Text('Localização'),
                ),
                ButtonSegment(
                  value: EpubReaderProgressDisplay.timeRemaining,
                  icon: Icon(Icons.schedule),
                  label: Text('Tempo restante'),
                ),
                ButtonSegment(
                  value: EpubReaderProgressDisplay.hidden,
                  icon: Icon(Icons.visibility_off),
                  label: Text('Ocultar'),
                ),
              ],
              selected: {widget.bindings.preferences.progressDisplay},
              onSelectionChanged: (v) => update(
                () => widget.bindings.updatePreferences(
                  widget.bindings.preferences.copyWith(
                    progressDisplay: v.first,
                  ),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mostrar relógio'),
              value: widget.bindings.preferences.showClock,
              onChanged: (v) => update(
                () => widget.bindings.updatePreferences(
                  widget.bindings.preferences.copyWith(showClock: v),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ações ao selecionar texto'),
              value: widget.bindings.preferences.annotationSelectionMenu,
              onChanged: (v) => update(
                () => widget.bindings.updatePreferences(
                  widget.bindings.preferences.copyWith(
                    annotationSelectionMenu: v,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Cor padrão dos destaques'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final option in const [
                  (0xFFFFD54F, 'Amarelo'),
                  (0xFF81C784, 'Verde'),
                  (0xFF64B5F6, 'Azul'),
                  (0xFFF06292, 'Rosa'),
                  (0xFFFFAB91, 'Coral'),
                  (0xFFB39DDB, 'Lilás'),
                  (0xFF80CBC4, 'Turquesa'),
                  (0xFFB0BEC5, 'Cinza'),
                ])
                  ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: Color(option.$1),
                      radius: 8,
                    ),
                    label: Text(option.$2),
                    selected:
                        widget.bindings.preferences.highlightColor == option.$1,
                    onSelected: (_) => update(
                      () => widget.bindings.updatePreferences(
                        widget.bindings.preferences.copyWith(
                          highlightColor: option.$1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Leitura em voz alta'),
              subtitle: const Text(
                'Lê a página atual, permite pausar/continuar e acompanha a palavra falada no indicador. Avance para outra página e inicie novamente.',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.bindings.isSpeaking)
                    IconButton.filledTonal(
                      tooltip: widget.bindings.isPaused
                          ? 'Continuar leitura'
                          : 'Pausar leitura',
                      onPressed: widget.bindings.failed
                          ? null
                          : widget.bindings.isPaused
                          ? widget.bindings.resumeTts
                          : widget.bindings.pauseTts,
                      icon: Icon(
                        widget.bindings.isPaused
                            ? Icons.play_arrow
                            : Icons.pause,
                      ),
                    ),
                  IconButton.filledTonal(
                    tooltip: widget.bindings.isSpeaking
                        ? 'Parar leitura'
                        : 'Ler página atual',
                    onPressed: widget.bindings.failed
                        ? null
                        : widget.bindings.startOrStopTts,
                    icon: Icon(
                      widget.bindings.isSpeaking
                          ? Icons.stop
                          : Icons.play_arrow,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Velocidade da leitura em voz alta'),
              subtitle: Text(
                '${(widget.bindings.preferences.speechRate * 100).round()}% da escala do motor de voz',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Voz utilizada'),
              subtitle: Text(
                widget.bindings.preferences.ttsVoiceName == null
                    ? 'Voz padrão do aparelho'
                    : '${widget.bindings.preferences.ttsVoiceName} · ${widget.bindings.preferences.ttsVoiceLocale ?? ''}',
              ),
              trailing: const Icon(Icons.record_voice_over_outlined),
              onTap: widget.bindings.chooseTtsVoice,
            ),
            Slider(
              value: widget.bindings.preferences.speechRate.clamp(0.25, 1.0),
              min: 0.25,
              max: 1.0,
              divisions: 15,
              label:
                  '${(widget.bindings.preferences.speechRate * 100).round()}%',
              onChanged: (value) => update(
                () => widget.bindings.updatePreferences(
                  widget.bindings.preferences.copyWith(speechRate: value),
                ),
              ),
            ),
            if (widget.bindings.supportsAndroidReaderControls)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.volume_up_outlined),
                title: const Text('Botões de volume viram páginas'),
                subtitle: Text(
                  widget.bindings.preferences.flow == EpubReaderFlow.paginated
                      ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                      : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
                ),
                value: widget.bindings.preferences.volumePageTurning,
                onChanged:
                    widget.bindings.preferences.flow != EpubReaderFlow.paginated
                    ? null
                    : (enabled) => update(
                        () => widget.bindings.updatePreferences(
                          widget.bindings.preferences.copyWith(
                            volumePageTurning: enabled,
                          ),
                        ),
                      ),
              ),
          ],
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
                  children: [fontTab(), layoutTab(), themesTab(), moreTab()],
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
                        Slider(
                          value: widget.bindings.preferences.screenBrightness
                              .clamp(0.0, 1.0),
                          min: 0,
                          max: 1,
                          divisions: 20,
                          label:
                              '${(widget.bindings.preferences.screenBrightness * 100).round()}%',
                          onChanged: (value) => update(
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

  bool _hasDuplicateThemeName(String name, {String? excludingId}) {
    final normalized = name.trim().toLowerCase();
    return widget.bindings.preferences.customThemes.any(
      (theme) =>
          theme.id != excludingId &&
          theme.name.trim().toLowerCase() == normalized,
    );
  }

  Future<String?> _askThemeName({
    String initialValue = '',
    bool isProfile = false,
  }) async {
    var name = initialValue;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isProfile
              ? initialValue.isEmpty
                    ? 'Novo perfil de leitura'
                    : 'Renomear perfil de leitura'
              : initialValue.isEmpty
              ? 'Novo tema'
              : 'Renomear tema',
        ),
        content: TextFormField(
          initialValue: initialValue,
          onChanged: (value) => name = value,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            labelText: isProfile ? 'Nome do perfil' : 'Nome do tema',
          ),
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, name),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _showThemeNameConflict() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Já existe um tema com esse nome.')),
    );
  }
}
