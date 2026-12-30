import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Hands [text] to another app. False where the system has no menu for that;
/// then it was copied instead.
Future<bool> shareText(String text) async {
  if (Platform.isAndroid) {
    await const MethodChannel('hoshi/links').invokeMethod<void>('share', text);
    return true;
  }
  await Clipboard.setData(ClipboardData(text: text));
  return false;
}

/// Whether [sharePicture] works here.
final bool canSharePictures = Platform.isAndroid;

/// Hands a picture to another app.
Future<void> sharePicture(Uint8List bytes, String name) async {
  final folder = Directory('${(await getTemporaryDirectory()).path}/shared');
  // Whoever got the last one has long read it.
  if (folder.existsSync()) await folder.delete(recursive: true);
  await folder.create(recursive: true);
  final file = File('${folder.path}/$name');
  await file.writeAsBytes(bytes);
  await const MethodChannel('hoshi/links')
      .invokeMethod<void>('shareFile', file.path);
}
