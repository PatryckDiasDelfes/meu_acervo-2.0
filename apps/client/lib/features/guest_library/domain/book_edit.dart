import 'dart:typed_data';

import 'entities/guest_copy.dart';

typedef BookEdit = ({
  GuestCopy book,
  Uint8List? cover,
  int quantity,
  String destination,
});
