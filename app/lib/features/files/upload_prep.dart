import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../orders/data/order_models.dart';

/// A file picked by the user (camera, gallery or files), before it is checked and sent.
class PickedFile {
  const PickedFile(this.name, this.bytes, {this.fromCamera = false});
  final String name;
  final Uint8List bytes;
  final bool fromCamera;

  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  bool get isImage => const {'jpg', 'jpeg', 'png', 'heic', 'heif', 'webp'}.contains(ext);
}

/// What will be uploaded, after the checks.
class ReadyFile {
  const ReadyFile(this.name, this.bytes, {this.note, this.photo});
  final String name;
  final Uint8List bytes;
  final String? note; // e.g. "The photo is sent as a PDF"
  final Uint8List? photo; // the shrunk picture, when a picture was chosen: what the stamp check looks at
}

class UploadRefused implements Exception {
  const UploadRefused(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The app's checks before an upload (the server checks everything again). [kind]: payment | pod | invoice.
/// - photos are shrunk to at most 2000 px on the long side (JPEG), so a 12 MP photo is not sent as 5 MB;
/// - a photo of the Proof of Delivery is sent as a one-page PDF;
/// - the type must be one the server accepts, the content must match the name (a renamed file is refused), the size must fit.
Future<ReadyFile> prepareUpload(String kind, PickedFile f, FileRule rule) async {
  var name = f.name;
  var bytes = f.bytes;
  String? note;
  Uint8List? photo;
  if (bytes.isEmpty) throw const UploadRefused('The file is empty.');

  if (f.isImage) {
    final shrunk = shrinkPhoto(bytes);
    if (shrunk == null) {
      throw UploadRefused('This picture (.${f.ext}) cannot be read. Please take the photo again or choose a JPG or PNG.');
    }
    bytes = shrunk;
    photo = shrunk;
    name = '${_stem(name)}.jpg';
    if (kind == 'pod') {
      bytes = await photoToPdf(bytes);
      name = '${_stem(name)}.pdf';
      note = 'The photo is sent as a PDF (the Proof of Delivery must be a document).';
    }
  }

  final ext = name.contains('.') ? name.substring(name.lastIndexOf('.') + 1).toLowerCase() : '';
  if (!rule.types.contains(ext)) {
    throw UploadRefused(kind == 'pod'
        ? 'Only PDF, Excel (xls, xlsx), Word (doc, docx) or CSV files can be uploaded.'
        : 'Only PDF, Excel (xls, xlsx), Word (doc, docx), CSV or image (jpg, jpeg, png) files can be uploaded.');
  }
  if (!contentMatches(bytes, ext)) throw UploadRefused('This file does not look like a real .$ext file.');
  if (bytes.length > rule.maxBytes) {
    throw UploadRefused('The file is too large. The limit is ${(rule.maxBytes / 1048576).toStringAsFixed(1).replaceAll('.0', '')} MB.');
  }
  return ReadyFile(name, bytes, note: note, photo: photo);
}

String _stem(String n) => n.contains('.') ? n.substring(0, n.lastIndexOf('.')) : n;

/// The same content check the server makes (orders.php ordPodContentOk), so a wrong file is refused before it is sent.
bool contentMatches(List<int> b, String ext) {
  bool starts(List<int> sig) => b.length >= sig.length && List.generate(sig.length, (i) => b[i] == sig[i]).every((x) => x);
  switch (ext) {
    case 'pdf':
      return starts([0x25, 0x50, 0x44, 0x46]);
    case 'xlsx':
    case 'docx':
      return starts([0x50, 0x4B, 0x03, 0x04]);
    case 'xls':
    case 'doc':
      return starts([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
    case 'csv':
      return b.isNotEmpty && !b.take(4096).contains(0);
    case 'jpg':
    case 'jpeg':
      return starts([0xFF, 0xD8, 0xFF]);
    case 'png':
      return starts([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  }
  return false;
}

/// A photo as a JPEG of at most [maxSide] px (turned upright using its EXIF orientation). Null when it cannot be decoded (e.g. HEIC).
Uint8List? shrinkPhoto(Uint8List bytes, {int maxSide = 2000, int quality = 82}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  var im = img.bakeOrientation(decoded);
  if (im.width > maxSide || im.height > maxSide) {
    im = im.width >= im.height ? img.copyResize(im, width: maxSide) : img.copyResize(im, height: maxSide);
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: quality));
}

/// A one-page A4 PDF holding the photo, fitted to the page.
Future<Uint8List> photoToPdf(Uint8List jpeg) async {
  final doc = pw.Document();
  final image = pw.MemoryImage(jpeg);
  doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(18), build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain))));
  return doc.save();
}
