import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

import 'epub_reader_settings_bindings.dart';

class EpubReaderThemeSettingsTab extends StatefulWidget {
  const EpubReaderThemeSettingsTab({
    super.key,
    required this.bindings,
    required this.update,
  });
  final EpubReaderSettingsBindings bindings;
  final Future<void> Function(Future<void> Function()) update;
  @override
  State<EpubReaderThemeSettingsTab> createState() => _ThemeTabState();
}

class _ThemeTabState extends State<EpubReaderThemeSettingsTab> {
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          'Temas predefinidos',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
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
          elevation: 0,
          color: widget.bindings.preferences.preset == item.$1
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            selected: widget.bindings.preferences.preset == item.$1,
            leading: Icon(switch (item.$1) {
              EpubReaderPreset.compact => Icons.format_line_spacing,
              EpubReaderPreset.standard => Icons.auto_stories_outlined,
              EpubReaderPreset.large => Icons.text_fields,
              _ => Icons.contrast,
            }),
            trailing: widget.bindings.preferences.preset == item.$1
                ? const Icon(Icons.check_circle_outline)
                : null,
            title: Text(item.$2),
            subtitle: Text(item.$3),
            onTap: () => widget.update(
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
          await widget.update(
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
        Text('Meus temas', style: Theme.of(context).textTheme.titleMedium),
        for (final theme in widget.bindings.preferences.customThemes)
          Card(
            child: ListTile(
              title: Text(theme.name),
              subtitle: Text(
                '${theme.preferences.fontFamily} · ${theme.preferences.fontSize} px',
              ),
              onTap: () => widget.update(
                () => widget.bindings.updatePreferences(
                  theme.preferences.copyWith(
                    customThemes: widget.bindings.preferences.customThemes,
                  ),
                ),
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'rename') {
                    final name = await _askThemeName(initialValue: theme.name);
                    if (name == null || name.trim().isEmpty) return;
                    if (_hasDuplicateThemeName(name, excludingId: theme.id)) {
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
                    await widget.update(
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
                        content: Text('O tema "${theme.name}" será removido.'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Excluir'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !mounted) return;
                    await widget.update(
                      () => widget.bindings.updatePreferences(
                        widget.bindings.preferences.copyWith(
                          customThemes: widget.bindings.preferences.customThemes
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
          onTap: () => widget.update(
            () => widget.bindings.updatePreferences(
              widget.bindings.preferences.withReadingAppearance(appearance),
            ),
          ),
        ),
      for (final entry in widget.bindings.profiles.entries)
        ListTile(
          leading: const Icon(Icons.bookmark_outline),
          title: Text(entry.key),
          onTap: () => widget.update(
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
                await widget.update(
                  () => widget.bindings.renameReadingProfile(entry.key),
                );
              } else if (action == 'delete') {
                await widget.update(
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
        onTap: () => widget.update(widget.bindings.saveReadingProfile),
      ),
    ],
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
