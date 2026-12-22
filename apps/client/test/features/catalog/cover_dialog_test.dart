import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_dialog.dart';

void main() {
  testWidgets('importa, mantém a prévia após falha e salva a capa privada', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('private-cover');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/capa.png');
    final original = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
          .drawColor(const ui.Color(0xff37aa90), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(72, 100);
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      image.dispose();
      picture.dispose();
      await file.writeAsBytes(bytes);
      return bytes;
    });
    const selector = MethodChannel('plugins.flutter.io/file_selector');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(selector, (_) async => [file.path]);
    addTearDown(() => messenger.setMockMethodCallHandler(selector, null));
    var saves = 0;
    var shares = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/settings')) {
        return http.Response('{"maxBytes":2000000}', 200);
      }
      if (request.url.path == '/catalog/shared-covers/a') {
        expect(jsonDecode(request.body), {'consent': true});
        shares++;
        return http.Response('{"status":"pending"}', 200);
      }
      expect(request.url.path, '/catalog/editions/a/cover');
      if (request.method == 'GET') return http.Response('', 404);
      expect(request.method, 'PUT');
      expect(
        base64Decode(jsonDecode(request.body)['data'] as String),
        original,
      );
      return ++saves == 1
          ? http.Response('', 503)
          : http.Response('{"saved":true}', 200);
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CoverDialog(
            edition: const Edition(
              id: 'a',
              workId: 'a',
              title: 'Livro de teste',
              category: Category.book,
              label: 'Edição',
            ),
            api: AcervoApi('https://example.test', client, () => 'fixture'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final import = find.text('Importar arquivo');
    await tester.ensureVisible(import);
    await tester.runAsync(() async {
      await tester.tap(import);
      for (
        var attempt = 0;
        attempt < 40 && find.byType(Image).evaluate().isEmpty;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(find.text('Salvar capa'));
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(find.text('Salvar capa'));
    await tester.pumpAndSettle();
    expect(saves, 2);
    expect(find.text('Capa privada salva.'), findsOneWidget);
    expect(shares, 0);
    final share = find.text('Contribuir com a capa salva');
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(shares, 0);

    await tester.tap(share);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Autorizar e enviar'));
    await tester.pumpAndSettle();
    expect(shares, 1);
  });
}
