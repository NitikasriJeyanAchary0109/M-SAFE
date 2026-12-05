import 'dart:typed_data';
import 'file_export_stub.dart'
    if (dart.library.io) 'file_export_io.dart'
    if (dart.library.html) 'file_export_web.dart' as impl;

Future<String> saveAndOpenBytes({
  required String filename,
  required Uint8List bytes,
  required String mimeType,
}) {
  return impl.saveAndOpenBytes(filename: filename, bytes: bytes, mimeType: mimeType);
}
