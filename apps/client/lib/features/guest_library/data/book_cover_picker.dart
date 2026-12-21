import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'cover_text.dart';

typedef BookCoverPhoto = ({List<String> lines, Uint8List? bytes});

class BookCoverPicker {
  final _picker = ImagePicker();
  static const _maximumBytes = 2000000;

  Future<BookCoverPhoto?> photograph() async {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1200,
      maxHeight: 1600,
      imageQuality: 80,
    );
    if (image == null) return null;
    final lines = await readCover(image.path);
    final bytes = await image.length() <= _maximumBytes
        ? await image.readAsBytes()
        : null;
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
    if (await image.length() > _maximumBytes) throw const FormatException();
    return image.readAsBytes();
  }
}
