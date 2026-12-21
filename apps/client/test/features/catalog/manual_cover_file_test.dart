import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/data/manual_cover_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('importa uma imagem válida e preserva o arquivo original', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xffeeaa77), ui.BlendMode.src);
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(64, 96);
    addTearDown(image.dispose);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final bytes = png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    expect(
      await readManualCoverFile(XFile.fromData(bytes), bytes.length),
      bytes,
    );
    await expectLater(
      readManualCoverFile(XFile.fromData(bytes), bytes.length - 1),
      throwsFormatException,
    );
  });

  test(
    'rejeita arquivo com extensão de imagem e conteúdo incompatível',
    () async {
      await expectLater(
        readManualCoverFile(
          XFile.fromData(Uint8List(32), name: 'capa.png'),
          2000000,
        ),
        throwsFormatException,
      );
    },
  );
}
