import 'dart:typed_data';

import '../../../catalog/data/isbn.dart';

/// Photos belong to the user. Search results belong to a specific edition.
class FormCover {
  FormCover(String raw) : _isbn = isbn13(raw);
  String? _isbn;
  String? get code => _isbn;
  Uint8List? _preview;
  Uint8List? get preview => _preview;
  bool _selected = false;
  bool _photo = false;
  Uint8List? get selection => _selected ? _preview : null;

  bool update(String raw) {
    final next = isbn13(raw);
    if (next == _isbn) return false;
    _isbn = next;
    if (!_photo) {
      _preview = null;
      _selected = false;
    }
    return true;
  }

  void clear() {
    _preview = null;
    _selected = false;
    _photo = false;
  }

  void choose(Uint8List bytes, {required bool photo}) {
    _preview = bytes;
    _selected = true;
    _photo = photo;
  }

  bool suggest(String raw, Uint8List? bytes) {
    if (_selected || bytes == null || _isbn == null || isbn13(raw) != _isbn) {
      return false;
    }
    _preview = bytes;
    return true;
  }
}
