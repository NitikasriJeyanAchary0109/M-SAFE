import 'dart:typed_data';

Future<String> saveAndOpenBytes({
  required String filename,
  required Uint8List bytes,
  required String mimeType,
}) async {
  return 'Prepared $filename (${bytes.length} bytes)';
}
