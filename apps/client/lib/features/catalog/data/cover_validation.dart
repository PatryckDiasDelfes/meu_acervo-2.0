import 'dart:typed_data';
import 'dart:ui' as ui;

/// Decode a small sample before accepting externally supplied bytes.
Future<bool> validCover(Uint8List bytes) async {
  if (bytes.length < 8 || bytes.length > 2000000) return false;
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final w = descriptor.width, h = descriptor.height;
    if (w < 72 || h < 90 || w * h > 12000000 || w / h > 1.6 || h / w > 3.5) {
      return false;
    }
    codec = await descriptor.instantiateCodec(
      targetWidth: 16,
      targetHeight: 20,
    );
    if (codec.frameCount != 1) return false;
    image = (await codec.getNextFrame()).image;
    final pixels = await image.toByteData();
    if (pixels == null) return false;
    final colors = <int>{};
    for (var i = 0; i < pixels.lengthInBytes; i += 4) {
      if (pixels.getUint8(i + 3) > 100) colors.add(pixels.getUint32(i));
      if (colors.length >= 6) return true;
    }
    return false;
  } catch (_) {
    return false;
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
}
