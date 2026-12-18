import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_profile_actions_controller.dart';

void main() {
  group('EpubReaderProfileActionsController', () {
    late EpubReaderPreferences current;
    late EpubReaderPreferences? accountDefaults;
    late List<String> messages;
    late List<String> changedProfiles;
    late EpubReaderPreferences? updated;
    late String? requestedName;
    late bool deleteConfirmed;
    late EpubReaderProfileActionsController controller;

    setUp(() {
      current = const EpubReaderPreferences();
      accountDefaults = null;
      messages = [];
      changedProfiles = [];
      updated = null;
      requestedName = 'Perfil novo';
      deleteConfirmed = true;
      controller = EpubReaderProfileActionsController(
        preferences: () => current,
        saveProfile: (name, value) async {
          if (name == 'Duplicado') throw StateError('duplicate');
          changedProfiles.add('save:$name');
        },
        renameProfile: (oldName, newName) async {
          if (newName == 'Duplicado') throw StateError('duplicate');
          changedProfiles.add('rename:$oldName:$newName');
        },
        deleteProfile: (name) async => changedProfiles.add('delete:$name'),
        persistAccountDefaults: (_) async {},
        loadAccountDefaults: () => accountDefaults,
        updatePreferences: (value) async {
          updated = value;
          current = value;
        },
        askName: (initialValue) async => requestedName,
        confirmDelete: (_) async => deleteConfirmed,
        isMounted: () => true,
        onChanged: () => changedProfiles.add('changed'),
        onMessage: messages.add,
      );
    });

    test('salva e renomeia perfil e notifica a tela', () async {
      await controller.saveReadingProfile();
      requestedName = 'Perfil renomeado';
      await controller.renameReadingProfile('Perfil antigo');

      expect(changedProfiles, [
        'save:Perfil novo',
        'changed',
        'rename:Perfil antigo:Perfil renomeado',
        'changed',
      ]);
      expect(messages, isEmpty);
    });

    test('trata nomes duplicados sem interromper a tela', () async {
      requestedName = 'Duplicado';
      await controller.saveReadingProfile();
      await controller.renameReadingProfile('Perfil antigo');

      expect(messages, [
        'Já existe um perfil com esse nome.',
        'Já existe um perfil com esse nome.',
      ]);
      expect(changedProfiles, isEmpty);
    });

    test('não exclui perfil sem confirmação', () async {
      deleteConfirmed = false;
      await controller.deleteReadingProfile('Perfil');
      expect(changedProfiles, isEmpty);
    });

    test('salva e aplica padrões de aparência da conta', () async {
      accountDefaults = const EpubReaderPreferences().copyWith(fontSize: 24);

      await controller.saveAccountDefaults();
      await controller.applyAccountDefaults();

      expect(messages, ['Padrão de leitura da conta salvo.']);
      expect(updated?.fontSize, 24);
    });
  });
}

