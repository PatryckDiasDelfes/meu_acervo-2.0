import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

import 'epub_reader_settings_bindings.dart';

import 'package:meu_acervo/features/epub/widgets/settings/epub_reader_slider_control.dart';

class EpubReaderMoreSettingsTab extends StatelessWidget {
  const EpubReaderMoreSettingsTab({
    super.key,
    required this.bindings,
    required this.update,
    required this.preview,
  });
  final EpubReaderSettingsBindings bindings;
  final Future<void> Function(Future<void> Function()) update;
  final ValueChanged<EpubReaderPreferences> preview;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const _SettingsSection('Ajustes da conta', Icons.tune),
      const Text('Use os ajustes deste livro como padrão para novas leituras.'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.save_outlined),
        title: const Text('Salvar como padrão da conta'),
        onTap: () => update(bindings.saveAccountDefaults),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.settings_backup_restore),
        title: const Text('Aplicar padrão da conta neste livro'),
        enabled: bindings.hasSavedAccountDefaults,
        onTap: () => update(bindings.applyAccountDefaults),
      ),

      const _SettingsSection('Conforto de leitura', Icons.straighten),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Régua de leitura'),
        subtitle: const Text(
          'Sobreposição visual disponível apenas no Android nesta versão.',
        ),
        value:
            bindings.preferences.rulerEnabled &&
            bindings.supportsAndroidReaderControls,
        onChanged: !bindings.supportsAndroidReaderControls
            ? null
            : (v) => update(
                () => bindings.updatePreferences(
                  bindings.preferences.copyWith(rulerEnabled: v),
                ),
              ),
      ),
      if (bindings.supportsAndroidReaderControls &&
          bindings.preferences.rulerEnabled) ...[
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
                selected: bindings.preferences.rulerColor == option.$2,
                onSelected: (_) => update(
                  () => bindings.updatePreferences(
                    bindings.preferences.copyWith(rulerColor: option.$2),
                  ),
                ),
              ),
          ],
        ),
        EpubReaderSliderControl(
          label: 'Opacidade da régua',
          value: '${(bindings.preferences.rulerOpacity * 100).round()}%',
          current: bindings.preferences.rulerOpacity,
          min: 0.05,
          max: 0.8,
          divisions: 15,
          onChanged: (v) =>
              preview(bindings.preferences.copyWith(rulerOpacity: v)),
          onChangeEnd: (v) => update(
            () => bindings.updatePreferences(
              bindings.preferences.copyWith(rulerOpacity: v),
            ),
          ),
        ),
        EpubReaderSliderControl(
          label: 'Altura da régua',
          value: '${bindings.preferences.rulerHeight.round()} px',
          current: bindings.preferences.rulerHeight,
          min: 20,
          max: 100,
          divisions: 16,
          onChanged: (v) =>
              preview(bindings.preferences.copyWith(rulerHeight: v)),
          onChangeEnd: (v) => update(
            () => bindings.updatePreferences(
              bindings.preferences.copyWith(rulerHeight: v),
            ),
          ),
        ),
      ],
      const _SettingsSection(
        'Progresso e indicadores',
        Icons.insights_outlined,
      ),
      const Text('Indicador no rodapé'),
      for (final option in const [
        (EpubReaderProgressDisplay.location, Icons.percent, 'Localização'),
        (
          EpubReaderProgressDisplay.timeRemaining,
          Icons.schedule,
          'Tempo restante',
        ),
        (EpubReaderProgressDisplay.hidden, Icons.visibility_off, 'Ocultar'),
      ])
        ListTile(
          leading: Icon(option.$2),
          title: Text(option.$3),
          trailing: bindings.preferences.progressDisplay == option.$1
              ? const Icon(Icons.check)
              : null,
          selected: bindings.preferences.progressDisplay == option.$1,
          onTap: () => update(
            () => bindings.updatePreferences(
              bindings.preferences.copyWith(progressDisplay: option.$1),
            ),
          ),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Mostrar relógio'),
        value: bindings.preferences.showClock,
        onChanged: (v) => update(
          () => bindings.updatePreferences(
            bindings.preferences.copyWith(showClock: v),
          ),
        ),
      ),
      const _SettingsSection('Seleção e destaques', Icons.highlight_alt),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ações ao selecionar texto'),
        value: bindings.preferences.annotationSelectionMenu,
        onChanged: (v) => update(
          () => bindings.updatePreferences(
            bindings.preferences.copyWith(annotationSelectionMenu: v),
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
              selected: bindings.preferences.highlightColor == option.$1,
              onSelected: (_) => update(
                () => bindings.updatePreferences(
                  bindings.preferences.copyWith(highlightColor: option.$1),
                ),
              ),
            ),
        ],
      ),
      const _SettingsSection(
        'Leitura em voz alta',
        Icons.record_voice_over_outlined,
      ),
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
            if (bindings.isSpeaking)
              IconButton.filledTonal(
                tooltip: bindings.isPaused
                    ? 'Continuar leitura'
                    : 'Pausar leitura',
                onPressed: bindings.failed
                    ? null
                    : bindings.isPaused
                    ? bindings.resumeTts
                    : bindings.pauseTts,
                icon: Icon(bindings.isPaused ? Icons.play_arrow : Icons.pause),
              ),
            IconButton.filledTonal(
              tooltip: bindings.isSpeaking
                  ? 'Parar leitura'
                  : 'Ler página atual',
              onPressed: bindings.failed ? null : bindings.startOrStopTts,
              icon: Icon(bindings.isSpeaking ? Icons.stop : Icons.play_arrow),
            ),
          ],
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Velocidade da leitura em voz alta'),
        subtitle: Text(
          '${(bindings.preferences.speechRate * 100).round()}% da escala do motor de voz',
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Voz utilizada'),
        subtitle: Text(
          bindings.preferences.ttsVoiceName == null
              ? 'Voz padrão do aparelho'
              : '${bindings.preferences.ttsVoiceName} · ${bindings.preferences.ttsVoiceLocale ?? ''}',
        ),
        trailing: const Icon(Icons.record_voice_over_outlined),
        onTap: bindings.chooseTtsVoice,
      ),
      EpubReaderSliderControl(
        label: 'Velocidade',
        value: '${(bindings.preferences.speechRate * 100).round()}%',
        current: bindings.preferences.speechRate,
        min: 0.25,
        max: 1.0,
        divisions: 15,
        onChanged: (value) =>
            preview(bindings.preferences.copyWith(speechRate: value)),
        onChangeEnd: (value) => update(
          () => bindings.updatePreferences(
            bindings.preferences.copyWith(speechRate: value),
          ),
        ),
      ),
      if (bindings.supportsAndroidReaderControls)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.volume_up_outlined),
          title: const Text('Botões de volume viram páginas'),
          subtitle: Text(
            bindings.preferences.flow == EpubReaderFlow.paginated
                ? 'Volume +: próxima página. Volume −: página anterior. Quando ativado, os botões deixam de alterar o volume de mídia durante a leitura.'
                : 'Disponível no modo paginado. Mude o layout para páginas para ativar.',
          ),
          value: bindings.preferences.volumePageTurning,
          onChanged: bindings.preferences.flow != EpubReaderFlow.paginated
              ? null
              : (enabled) => update(
                  () => bindings.updatePreferences(
                    bindings.preferences.copyWith(volumePageTurning: enabled),
                  ),
                ),
        ),
    ],
  );
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection(this.label, this.icon);
  final String label;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
        ],
      ),
    );
  }
}
