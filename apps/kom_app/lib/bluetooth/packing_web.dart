import 'dart:typed_data';

class Packer {
  Uint8List pack(Uint8List data) => throw UnsupportedError('Kein Bluetooth');
}

class Unpacker {
  Unpacker({required this.maxLength});
  final int maxLength;

  Uint8List unpack(Uint8List data) => throw UnsupportedError('Kein Bluetooth');
}
