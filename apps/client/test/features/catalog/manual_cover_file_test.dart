import 'dart:async';
import 'dart:math';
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
      readManualCoverFile(XFile.fromData(bytes), 1),
      throwsFormatException,
    );
  });

  test('reduz uma foto grande para caber no envio', () async {
    const size = 1100;
    final pixels = Uint8List(size * size * 4);
    final random = Random(1);
    for (var i = 0; i < pixels.length; i += 4) {
      pixels[i] = random.nextInt(256);
      pixels[i + 1] = random.nextInt(256);
      pixels[i + 2] = random.nextInt(256);
      pixels[i + 3] = 255;
    }
    final decoded = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      size,
      size,
      ui.PixelFormat.rgba8888,
      decoded.complete,
    );
    final image = await decoded.future;
    addTearDown(image.dispose);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    expect(png.lengthInBytes, greaterThan(defaultCoverMaxBytes));
    final fitted = await readManualCoverFile(
      XFile.fromData(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      ),
      defaultCoverMaxBytes,
    );
    expect(fitted.length, lessThanOrEqualTo(defaultCoverMaxBytes));
    final buffer = await ui.ImmutableBuffer.fromUint8List(fitted);
    addTearDown(buffer.dispose);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    addTearDown(descriptor.dispose);
    expect(descriptor.width, descriptor.height);
    expect(descriptor.width, inInclusiveRange(560, size - 1));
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
