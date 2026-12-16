import 'dart:io';

import 'package:flutter/foundation.dart';

/// Writes the run next to the app's temp files and returns where it landed.
///
/// A real app would hand this to a share sheet (`share_plus`) or upload it;
/// the demo keeps its dependencies thin and just writes the file.
Future<String> saveRunFile(String fileName, Uint8List bytes) async {
  final file = File('${Directory.systemTemp.path}/$fileName');
  await file.writeAsBytes(bytes);
  return file.path;
}
