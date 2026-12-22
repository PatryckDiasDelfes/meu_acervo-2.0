import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'cover_text.dart';
import '../../catalog/data/manual_cover_file.dart';

typedef BookCoverPhoto = ({List<String> lines, Uint8List? bytes});

class BookCoverPicker {
  final _picker = ImagePicker();

  Future<BookCoverPhoto?> photograph() async {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1200,
      maxHeight: 1600,
      imageQuality: 80,
    );
    if (image == null) return null;
    final lines = await readCover(image.path);
    Uint8List? bytes;
    try {
      bytes = await readManualCoverFile(image, defaultCoverMaxBytes);
    } catch (_) {
      // OCR can still suggest a title when the cover cannot be attached.
    }
    return (lines: lines, bytes: bytes);
  }

  Future<Uint8List?> image({bool camera = false}) async {
    final image = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 900,
      imageQuality: 85,
    );
    if (image == null) return null;
    return readManualCoverFile(image, defaultCoverMaxBytes);
  }
}
