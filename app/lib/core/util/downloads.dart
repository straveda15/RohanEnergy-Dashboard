import 'dart:io' show Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('portal/downloads');

/// Set by main(): puts "Download complete" in the phone's notification bar. [uri] opens the file (null where the phone gives none).
Future<void> Function(String name, String? uri, String mime)? notifyDownloaded;

/// Saves a file where the user will look for it: on Android the phone's Downloads folder (MainActivity.kt); on an older Android or an
/// iPhone the system's "save as". False when the user cancelled that.
Future<bool> saveToDownloads(Uint8List bytes, String name, String mime) async {
  String? uri;
  if (Platform.isAndroid) uri = await _channel.invokeMethod<String>('save', {'name': name, 'mime': mime, 'bytes': bytes});
  if (uri == null && await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime, dialogTitle: 'Save $name') == null) return false;
  try {
    await notifyDownloaded?.call(name, uri, mime);
  } catch (_) {/* the file is saved; a phone that cannot show the notice is no failure */}
  return true;
}

/// Opens a file saved above, in the phone's app for it; the Downloads list when no app opens that kind.
Future<void> openDownload(String uri, String mime) => _channel.invokeMethod<void>('open', {'uri': uri, 'mime': mime});

/// What to tell the user after a save.
String savedMessage(String name) => Platform.isAndroid ? '$name saved to Downloads' : '$name saved';
