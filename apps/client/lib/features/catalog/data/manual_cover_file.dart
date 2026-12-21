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

Future<Uint8List> readManualCoverFile(XFile file, int maxBytes) async {
  if (await file.length() > maxBytes) throw const FormatException('Tamanho');
  final bytes = await file.readAsBytes();
  if (bytes.length > maxBytes || !_supportedImage(bytes)) {
    throw const FormatException('Formato');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 12000000) {
        throw const FormatException('Resolução');
      }
      final landscape = descriptor.width > descriptor.height;
      final codec = await descriptor.instantiateCodec(
        targetWidth: landscape ? 96 : null,
        targetHeight: landscape ? null : 96,
      );
      try {
        if (codec.frameCount != 1) throw const FormatException('Animação');
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
  return bytes;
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
