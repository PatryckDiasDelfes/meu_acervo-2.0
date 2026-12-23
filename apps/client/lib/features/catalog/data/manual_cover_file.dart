import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

const _images = XTypeGroup(
  label: 'Imagens de capa',
  extensions: ['jpg', 'jpeg', 'png', 'webp'],
  mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
  uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'org.webmproject.webp'],
);

Future<Uint8List?> pickManualCoverFile(int maxBytes) async {
  final file = await openFile(acceptedTypeGroups: [_images]);
  if (file == null) return null;
  return readManualCoverFile(file, maxBytes);
}

const defaultCoverMaxBytes = 2000000;
const _maxInputBytes = 32 * 1024 * 1024;
const _maxInputPixels = 50000000;
const _maxOriginalPixels = 12000000;

Future<Uint8List> readManualCoverFile(XFile file, int maxBytes) async {
  if (await file.length() > _maxInputBytes) {
    throw const FormatException('O arquivo excede 32 MB.');
  }
  final bytes = await file.readAsBytes();
  if (bytes.length > _maxInputBytes) {
    throw const FormatException('O arquivo excede 32 MB.');
  }
  if (!_supportedImage(bytes)) {
    throw const FormatException('Escolha uma imagem JPG, PNG ou WebP.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final pixels = descriptor.width * descriptor.height;
      if (pixels > _maxInputPixels) {
        throw const FormatException('A imagem excede 50 megapixels.');
      }
      final landscape = descriptor.width > descriptor.height;
      final longest = math.max(descriptor.width, descriptor.height);
      final keepOriginal =
          bytes.length <= maxBytes && pixels <= _maxOriginalPixels;
      final sizes = keepOriginal
          ? [96]
          : [1400, 1050, 800, 560, 360, 240, 160, 96];
      for (final size in sizes) {
        final target = math.min(size, longest);
        if (!keepOriginal && size != sizes.first && target == longest) continue;
        final codec = await descriptor.instantiateCodec(
          targetWidth: landscape ? target : null,
          targetHeight: landscape ? null : target,
        );
        try {
          if (codec.frameCount != 1) {
            throw const FormatException('Escolha uma imagem sem animação.');
          }
          final frame = await codec.getNextFrame();
          try {
            if (keepOriginal) return bytes;
            final png = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (png != null && png.lengthInBytes <= maxBytes) {
              return png.buffer.asUint8List(
                png.offsetInBytes,
                png.lengthInBytes,
              );
            }
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
      throw const FormatException(
        'Não foi possível reduzir a imagem ao tamanho aceito.',
      );
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

bool _supportedImage(Uint8List bytes) {
  if (bytes.length < 12) return false;
  final jpeg = bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff;
  final png = const [
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
  ].indexed.every((entry) => bytes[entry.$1] == entry.$2);
  final webp =
      String.fromCharCodes(bytes, 0, 4) == 'RIFF' &&
      String.fromCharCodes(bytes, 8, 12) == 'WEBP';
  return jpeg || png || webp;
}
