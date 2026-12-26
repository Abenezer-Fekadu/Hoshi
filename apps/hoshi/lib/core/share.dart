import 'dart:io';

import 'package:flutter/services.dart';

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
