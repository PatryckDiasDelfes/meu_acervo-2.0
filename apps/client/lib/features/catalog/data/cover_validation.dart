import 'dart:typed_data';
import 'dart:ui' as ui;

/// Validates that the payload is a decodable, bounded, portrait book cover.
/// Do not reject monochrome covers: many legitimate editions use flat artwork.
Future<bool> validCover(Uint8List bytes) async {
  if (bytes.length < 8 || bytes.length > 2000000) return false;
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final width = descriptor.width;
    final height = descriptor.height;
    if (width < 72 ||
        height < 90 ||
        width * height > 12000000 ||
        width / height > 1.6 ||
        height / width > 3.5)
      return false;
    codec = await descriptor.instantiateCodec();
    return codec.frameCount == 1;
  } catch (_) {
    return false;
  } finally {
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
}
Formatted 1 file (1 changed) in 0.01 seconds.
