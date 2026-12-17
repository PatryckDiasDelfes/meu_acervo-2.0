import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controller.dart';

class _FailingBox extends Fake implements Box<dynamic> {
  final Map<dynamic, dynamic> data = {};
  bool failWrites = false;

  @override
  bool get isOpen => true;

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => data[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async {
    if (failWrites) throw StateError('Disco sem espaço');
    data[key] = value;
  }
}

void main() {
  late Directory directory;
  late Box<dynamic> library;
  late EpubReaderController controller;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'epub-reader-controller-',
    );
    Hive.init(directory.path);
    library = await Hive.openBox<dynamic>('reader-controller');
    SharedPreferences.setMockInitialValues({});
    controller = EpubReaderController(
      book: {
        'id': 'book-controller',
        'bytes': [1, 2, 3, 4],
      },
      library: library,
    );
  });

  tearDown(() async {
    await controller.dispose();
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('vincula posições e cache ao conteúdo exato do EPUB', () async {
    await library.put('book-controller', {
      'id': 'book-controller',
      'bytes': [1, 2, 3, 4],
      'cfi': 'epubcfi(/6/4)',
      'locations': '["loc-1","loc-2"]',
      'positionContentHash': controller.contentHash,
      'locationsContentHash': controller.contentHash,
    });

    expect(controller.resumableCfi, 'epubcfi(/6/4)');
    expect(controller.cachedLocations, '["loc-1","loc-2"]');

    final staleController = EpubReaderController(
      book: {
        'id': 'book-controller',
        'bytes': [9, 8, 7],
        'cfi': 'epubcfi(/6/4)',
        'locations': '["loc-1","loc-2"]',
        'positionContentHash': controller.contentHash,
        'locationsContentHash': controller.contentHash,
      },
      library: library,
    );

    expect(staleController.resumableCfi, isNull);
    expect(staleController.cachedLocations, isNull);
    await staleController.dispose();
  });

  test('reutiliza o hash validado salvo no registro do EPUB', () {
    final cachedController = EpubReaderController(
      book: {
        'id': 'book-controller',
        'bytes': [1, 2, 3, 4],
        'sha256': 'sha256-validado-no-import',
      },
      library: library,
    );

    expect(cachedController.contentHash, 'sha256-validado-no-import');
  });

  test('salva hash do documento junto da posição e das locations', () async {
    await library.put('book-controller', {
      'id': 'book-controller',
      'bytes': [1, 2, 3, 4],
    });

    await controller.saveLocations('["location-a","location-b"]');
    await controller.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/8)',
        endCfi: 'epubcfi(/6/10)',
        progress: 0.6,
      ),
    );
    await controller.flushPosition();

    final saved = library.get('book-controller') as Map;
    expect(saved['locationsContentHash'], controller.contentHash);
    expect(saved['positionContentHash'], controller.contentHash);
    expect(controller.cachedLocations, '["location-a","location-b"]');
    expect(controller.resumableCfi, 'epubcfi(/6/8)');
  });

  test('mantém a posição pendente quando a gravação local falha', () async {
    final box = _FailingBox()
      ..data['book-controller'] = {
        'id': 'book-controller',
        'title': 'Livro de teste',
      }
      ..failWrites = true;
    final subject = EpubReaderController(
      book: {
        'id': 'book-controller',
        'bytes': [1, 2, 3, 4],
      },
      library: box,
    );

    await subject.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/12)',
        endCfi: 'epubcfi(/6/14)',
        progress: 0.73,
      ),
    );
    await subject.flushPosition();

    expect(subject.hasPendingPosition, isTrue);
    expect(subject.positionPersistenceError, isA<StateError>());
    expect(box.data['book-controller']['cfi'], isNull);

    box.failWrites = false;
    await subject.flushPosition();

    expect(subject.hasPendingPosition, isFalse);
    expect(box.data['book-controller']['cfi'], 'epubcfi(/6/12)');
    expect(box.data['book-controller']['progress'], 0.73);
    expect(subject.positionPersistenceError, isNull);
    await subject.dispose();
  });

  test(
    'carrega preferências padrão quando não há configuração salva',
    () async {
      final preferences = await controller.loadPreferences();

      expect(preferences.fontSize, const EpubReaderPreferences().fontSize);
      expect(preferences.theme, EpubReaderTheme.light);
    },
  );

  test('persiste preferências específicas do livro', () async {
    final updated = const EpubReaderPreferences().copyWith(
      fontSize: 26,
      theme: EpubReaderTheme.sepia,
      lineHeight: 1.9,
    );

    await controller.persistPreferences(updated);
    final restored = await controller.loadPreferences();

    expect(restored.fontSize, 26);
    expect(restored.theme, EpubReaderTheme.sepia);
    expect(restored.lineHeight, 1.9);
  });

  test('persiste a posição sem apagar metadados do livro', () async {
    await library.put('book-controller', {
      'id': 'book-controller',
      'title': 'Livro com metadados',
      'annotations': [
        {'cfi': 'annotation-cfi', 'text': 'Trecho salvo'},
      ],
      'locations': 'cached-locations',
    });

    await controller.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/4)',
        endCfi: 'epubcfi(/6/6)',
        progress: 0.42,
      ),
    );
    await controller.flushPosition();

    final saved = library.get('book-controller') as Map;
    expect(saved['cfi'], 'epubcfi(/6/4)');
    expect(saved['progress'], 0.42);
    expect(saved['title'], 'Livro com metadados');
    expect(saved['locations'], 'cached-locations');
    expect(saved['annotations'], hasLength(1));
    expect(saved['positionChangedAt'], isA<String>());
  });

  test('ignora posição com progresso inválido', () async {
    await library.put('book-controller', {'id': 'book-controller'});

    await controller.savePosition(
      EpubLocation(
        startCfi: 'epubcfi(/6/4)',
        endCfi: 'epubcfi(/6/6)',
        progress: double.nan,
      ),
    );
    await controller.flushPosition();

    final saved = library.get('book-controller') as Map;
    expect(saved.containsKey('cfi'), isFalse);
  });

  test('salva, renomeia e remove perfis de leitura', () async {
    final appearance = const EpubReaderPreferences().copyWith(
      fontSize: 22,
      theme: EpubReaderTheme.green,
    );

    await controller.saveProfile('Confortável', appearance);
    expect(controller.readProfiles().keys, contains('Confortável'));

    await controller.renameProfile('Confortável', 'Leitura noturna');
    expect(controller.readProfiles().keys, contains('Leitura noturna'));
    expect(controller.readProfiles().keys, isNot(contains('Confortável')));

    await controller.deleteProfile('Leitura noturna');
    expect(controller.readProfiles(), isEmpty);
  });

  test('não permite duplicar nomes de perfis', () async {
    await controller.saveProfile('Padrão', const EpubReaderPreferences());

    await expectLater(
      controller.saveProfile(' padrão ', const EpubReaderPreferences()),
      throwsA(isA<StateError>()),
    );
  });

  test('salva e recupera padrão de aparência da conta', () async {
    final appearance = const EpubReaderPreferences().copyWith(
      fontSize: 24,
      theme: EpubReaderTheme.amoled,
    );

    await controller.saveAccountDefaults(appearance);
    final restored = controller.loadAccountDefaults();

    expect(restored, isNotNull);
    expect(restored!.fontSize, 24);
    expect(restored.theme, EpubReaderTheme.amoled);
  });
}
