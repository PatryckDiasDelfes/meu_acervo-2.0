import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/epub/data/epub_position_sync.dart';
import 'package:meu_acervo/features/epub/pages/epub_reader_page.dart';
import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_viewer.dart';
import 'package:meu_acervo/features/epub/widgets/settings/epub_reader_settings_sheet.dart';

class _BookBox extends Fake implements Box<dynamic> {
  final data = <dynamic, dynamic>{};
  @override
  bool get isOpen => true;
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => data[key] ?? defaultValue;
  @override
  Future<void> put(dynamic key, dynamic value) async {
    data[key] = value;
  }
}

class _DelayedPosition extends Fake implements EpubPositionSync {
  final response = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> reconcile(Map<String, dynamic> local) =>
      response.future;
}

void main() {
  const local = 'epubcfi(/6/2)';
  const remote = 'epubcfi(/6/8)';
  for (final (timeout, accept) in [
    (false, true),
    (false, false),
    (true, false),
  ]) {
    testWidgets(
      'abre com a posição esperada (timeout: $timeout, aceita a da conta: $accept)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await SharedPreferences.getInstance();
        final box = _BookBox();
        final sync = _DelayedPosition();
        final book = <String, dynamic>{
          'id': 'book',
          'bytes': [1],
          'sha256': 'hash',
          'cfi': local,
        };
        box.data['book'] = book;
        EpubReaderViewer? viewer;
        await tester.pumpWidget(
          MaterialApp(
            home: EpubReaderPage(
              book: book,
              box: box,
              positionSync: sync,
              viewerBuilder: (value) {
                viewer = value;
                return const SizedBox();
              },
            ),
          ),
        );
        await tester.pump();
        expect(viewer, isNull);
        if (timeout) {
          await tester.pump(const Duration(seconds: 4));
        } else {
          sync.response.complete({
            'cfi': remote,
            'progress': .5,
            'positionChangedAt': '2026-12-18T10:00:00Z',
          });
        }
        await tester.pump();
        await tester.pump();
        if (!timeout) {
          expect(viewer, isNull);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(
            find.text(
              accept ? 'Retomar posição da conta' : 'Continuar neste aparelho',
            ),
          );
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
        }
        expect(viewer?.initialCfi, accept ? remote : local);
        if (timeout) {
          sync.response.complete({'cfi': remote, 'progress': .5});
          await tester.pump();
          expect(box.data['book']['cfi'], local);
        }
      },
    );
  }

  testWidgets('tentar novamente cria viewer com a fonte atual', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final box = _BookBox();
    final book = <String, dynamic>{
      'id': 'book',
      'bytes': [1],
      'sha256': 'hash',
    };
    box.data['book'] = book;
    EpubReaderViewer? viewer;
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: book,
          box: box,
          showControlsInitially: true,
          viewerBuilder: (value) {
            viewer = value;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
    final first = viewer!;
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    final sheet = tester.widget<EpubReaderSettingsSheet>(
      find.byType(EpubReaderSettingsSheet),
    );
    sheet.bindings.previewPreferences(
      sheet.bindings.preferences.copyWith(fontSize: 31),
    );
    Navigator.of(tester.element(find.byType(EpubReaderSettingsSheet))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    first.onLoadError(const _LoadError());
    await tester.pump();
    await tester.tap(find.text('Tentar novamente'));
    await tester.pump();
    expect(viewer, isNot(same(first)));
    expect(viewer?.displaySettings.fontSize, 31);
  });
}

class _LoadError {
  const _LoadError();
  String get message => 'Falha simulada';
}
