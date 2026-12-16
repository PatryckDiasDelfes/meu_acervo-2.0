import 'dart:typed_data';

export 'range_stub.dart' if (dart.library.io) 'range_io.dart';

abstract interface class RangeSource {
  int get size;
  Future<Uint8List> read(int offset, int length);
  Future<void> close();
}
