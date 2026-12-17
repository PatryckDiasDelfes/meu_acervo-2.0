import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

typedef EpubReaderProfileAskName = Future<String?> Function(
  String initialValue,
);
typedef EpubReaderProfileConfirmDelete = Future<bool> Function(String name);

/// Orquestra os fluxos de perfis nomeados e preferências padrão da conta.
class EpubReaderProfileActionsController {
  const EpubReaderProfileActionsController({
    required this.preferences,
    required this.saveProfile,
    required this.renameProfile,
    required this.deleteProfile,
    required this.persistAccountDefaults,
    required this.loadAccountDefaults,
    required this.updatePreferences,
    required this.askName,
    required this.confirmDelete,
    required this.isMounted,
    required this.onChanged,
    required this.onMessage,
  });

  final EpubReaderPreferences Function() preferences;
  final Future<void> Function(String name, EpubReaderPreferences value)
  saveProfile;
  final Future<void> Function(String oldName, String newName) renameProfile;
  final Future<void> Function(String name) deleteProfile;
  final Future<void> Function(EpubReaderPreferences value)
  persistAccountDefaults;
  final EpubReaderPreferences? Function() loadAccountDefaults;
  final Future<void> Function(EpubReaderPreferences value) updatePreferences;
  final EpubReaderProfileAskName askName;
  final EpubReaderProfileConfirmDelete confirmDelete;
  final bool Function() isMounted;
  final void Function() onChanged;
  final void Function(String message) onMessage;

  Future<void> saveReadingProfile() async {
    final name = (await askName(''))?.trim();
    if (!isMounted() || name == null || name.isEmpty) return;
    try {
      await saveProfile(name, preferences());
      if (isMounted()) onChanged();
    } on StateError {
      if (isMounted()) onMessage('Já existe um perfil com esse nome.');
    }
  }

  Future<void> renameReadingProfile(String currentName) async {
    final name = (await askName(currentName))?.trim();
    if (!isMounted() ||
        name == null ||
        name.isEmpty ||
        name == currentName) {
      return;
    }
    try {
      await renameProfile(currentName, name);
      if (isMounted()) onChanged();
    } on StateError {
      if (isMounted()) onMessage('Já existe um perfil com esse nome.');
    }
  }

  Future<void> deleteReadingProfile(String name) async {
    final confirmed = await confirmDelete(name);
    if (!confirmed || !isMounted()) return;
    await deleteProfile(name);
    if (isMounted()) onChanged();
  }

  Future<void> saveAccountDefaults() async {
    await persistAccountDefaults(preferences());
    if (isMounted()) {
      onMessage('Padrão de leitura da conta salvo.');
    }
  }

  Future<void> applyAccountDefaults() async {
    final defaults = loadAccountDefaults();
    if (defaults == null || !isMounted()) return;
    await updatePreferences(preferences().withReadingAppearance(defaults));
  }
}
