import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' hide PickedFile;

import 'upload_prep.dart';

/// Where a file comes from. The real one opens the phone's camera / photo picker / file picker; tests use a fake.
abstract class FileSource {
  /// Null = the user cancelled. Throws [AccessDenied] when the app may not use the camera / photos.
  Future<PickedFile?> camera();
  Future<PickedFile?> gallery();
  Future<PickedFile?> document(List<String> extensions);
}

class AccessDenied implements Exception {
  const AccessDenied(this.message);
  final String message;
}

final fileSourceProvider = Provider<FileSource>((ref) => DeviceFileSource());

class DeviceFileSource implements FileSource {
  final _picker = ImagePicker();

  // maxWidth / imageQuality also make iOS hand over a JPEG instead of HEIC
  Future<PickedFile?> _image(ImageSource source) async {
    try {
      final x = await _picker.pickImage(source: source, maxWidth: 2400, maxHeight: 2400, imageQuality: 85, requestFullMetadata: false);
      if (x == null) return null;
      return PickedFile(x.name, await x.readAsBytes(), fromCamera: source == ImageSource.camera);
    } on PlatformException catch (e) {
      if (e.code.contains('access_denied') || e.code.contains('permission')) {
        throw AccessDenied(source == ImageSource.camera
            ? 'This app is not allowed to use the camera. Allow it in Settings, or choose a photo or a file instead.'
            : 'This app is not allowed to use your photos. Allow it in Settings, or choose a file instead.');
      }
      if (e.code == 'no_available_camera') throw const AccessDenied('This device has no camera. Choose a photo or a file instead.');
      rethrow;
    }
  }

  @override
  Future<PickedFile?> camera() => _image(ImageSource.camera);

  @override
  Future<PickedFile?> gallery() => _image(ImageSource.gallery);

  @override
  Future<PickedFile?> document(List<String> extensions) async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
    if (f == null) return null;
    return PickedFile(f.name, await f.readAsBytes());
  }
}
