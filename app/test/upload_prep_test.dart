import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/orders/data/order_models.dart';

/// A photo like a phone camera makes: big, detailed (so it does not compress to nothing).
Uint8List bigPhoto({int w = 4000, int h = 3000}) {
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      im.setPixelRgb(x, y, (x * 7 + y * 13) % 256, (x * x + y) % 256, (x ^ y) % 256);
    }
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: 95));
}

void main() {
  const receipt = FileRule(maxBytes: 10485760, types: ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv', 'jpg', 'jpeg', 'png']);
  const pod = FileRule(maxBytes: 10485760, types: ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv']);

  test('a big camera photo is shrunk to at most 2000 px and stays a JPEG', () async {
    final raw = bigPhoto();
    final r = await prepareUpload('payment', PickedFile('IMG_0001.jpeg', raw, fromCamera: true), receipt);
    final im = img.decodeJpg(r.bytes)!;
    expect(im.width, 2000);
    expect(im.height, 1500);
    expect(r.name, 'IMG_0001.jpg');
    expect(r.bytes.length, lessThan(raw.length));
  });

  test('a photo of the Proof of Delivery is sent as a one-page PDF', () async {
    final r = await prepareUpload('pod', PickedFile('pod.png', Uint8List.fromList(img.encodePng(img.Image(width: 50, height: 80)))), pod);
    expect(r.name, 'pod.pdf');
    expect(String.fromCharCodes(r.bytes.take(4)), '%PDF');
    expect(r.note, contains('sent as a PDF'));
  });

  test('a type the server does not take is refused (with the server\'s words)', () async {
    expect(() => prepareUpload('payment', PickedFile('tool.exe', Uint8List.fromList([0x4D, 0x5A, 1])), receipt),
        throwsA(isA<UploadRefused>().having((e) => e.message, 'm', contains('Only PDF, Excel'))));
    expect(() => prepareUpload('pod', PickedFile('sheet.jpg.txt', Uint8List.fromList([1, 2])), pod), throwsA(isA<UploadRefused>()));
  });

  test('a renamed file (text called .pdf) is refused', () async {
    expect(() => prepareUpload('payment', PickedFile('receipt.pdf', Uint8List.fromList('hello'.codeUnits)), receipt),
        throwsA(isA<UploadRefused>().having((e) => e.message, 'm', 'This file does not look like a real .pdf file.')));
  });

  test('over the limit: refused before sending', () async {
    final big = Uint8List(1024 * 1024 + 10)..setAll(0, '%PDF-1.4'.codeUnits);
    expect(() => prepareUpload('payment', PickedFile('big.pdf', big), const FileRule(maxBytes: 1024 * 1024, types: ['pdf'])),
        throwsA(isA<UploadRefused>().having((e) => e.message, 'm', 'The file is too large. The limit is 1 MB.')));
  });

  test('a picture that cannot be read (e.g. HEIC from the Files app) is refused with a clear message', () async {
    expect(() => prepareUpload('payment', PickedFile('IMG.heic', Uint8List.fromList(List.filled(100, 7))), receipt),
        throwsA(isA<UploadRefused>().having((e) => e.message, 'm', contains('cannot be read'))));
  });

  test('a real PDF passes unchanged', () async {
    final pdf = Uint8List.fromList('%PDF-1.4\n%%EOF\n'.codeUnits);
    final r = await prepareUpload('pod', PickedFile('pod.pdf', pdf), pod);
    expect(r.bytes, pdf);
    expect(r.name, 'pod.pdf');
  });
}
