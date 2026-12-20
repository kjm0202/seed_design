import 'dart:io';
import 'dart:typed_data';

Future<ByteData> readTestAsset(String path) async =>
    ByteData.sublistView(await File(path).readAsBytes());

void useTestFontFamily() {}
