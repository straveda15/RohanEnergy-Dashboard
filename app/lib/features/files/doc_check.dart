import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import 'upload_prep.dart';

/// Does a Proof of Delivery carry the receiver's stamp and signature? The server asks an AI service (app.php doc_check).
/// It only warns: when the check cannot be made, or finds nothing, the user may still upload.
class DocCheck {
  const DocCheck({this.checked = true, this.stamp = false, this.signature = false, this.note = '', this.why = ''});
  const DocCheck.notChecked(String why) : this(checked: false, why: why);
  final bool checked, stamp, signature;
  final String note, why;

  bool get missing => checked && !(stamp && signature);
}

const _unavailable = 'the checking service is not available right now';

/// The pictures to look at: the photo itself, or the first two pages of a PDF drawn on the phone.
Future<List<List<int>>> _pictures(ReadyFile f) async {
  if (f.photo != null) return [f.photo!];
  if (!f.name.toLowerCase().endsWith('.pdf')) return const [];
  final out = <List<int>>[];
  await for (final page in Printing.raster(f.bytes, dpi: 120)) {
    out.add(await page.toPng());
    if (out.length == 2) break;
  }
  return out;
}

Future<DocCheck> _check(ApiClient api, String kind, ReadyFile f) async {
  try {
    final pictures = await _pictures(f).timeout(const Duration(seconds: 20));
    if (pictures.isEmpty) return const DocCheck.notChecked('only photos and PDF files can be checked');
    var stamp = false, signature = false;
    var note = '';
    for (final (i, p) in pictures.indexed) {
      final j = await api.upload('app.php', {'action': 'doc_check', 'kind': kind}, 'page${i + 1}.${f.photo != null ? 'jpg' : 'png'}', p).timeout(const Duration(seconds: 45));
      if (j['checked'] != true) return DocCheck.notChecked('${j['why'] ?? _unavailable}');
      stamp = stamp || j['stamp'] == true;
      signature = signature || j['signature'] == true;
      note = '${j['note'] ?? ''}';
      if (stamp && signature) break; // the second page is only needed when something is still missing
    }
    return DocCheck(stamp: stamp, signature: signature, note: note);
  } catch (_) {
    return const DocCheck.notChecked(_unavailable);
  }
}

/// Replaced in tests.
final docCheckProvider = Provider<Future<DocCheck> Function(String kind, ReadyFile f)>((ref) {
  final api = ref.read(apiClientProvider);
  return (kind, f) => _check(api, kind, f);
});

/// Runs the check behind a "Checking…" window.
Future<DocCheck> checkWithProgress(BuildContext context, WidgetRef ref, String kind, ReadyFile f) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
          SizedBox(width: 16),
          Expanded(child: Text('Checking for a stamp and signature…')),
        ]),
      ),
    ),
  );
  final result = await ref.read(docCheckProvider)(kind, f);
  nav.pop();
  return result;
}

/// The result, in the "Upload" window.
class DocCheckResult extends StatelessWidget {
  const DocCheckResult(this.check, {super.key});
  final DocCheck check;

  Widget _line(bool ok, String yes, String no) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Icon(ok ? Icons.check_circle : Icons.warning_amber_rounded, size: 18, color: ok ? const Color(0xFF047857) : const Color(0xFFC81E1E)),
          const SizedBox(width: 8),
          Expanded(child: Text(ok ? yes : no, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ok ? const Color(0xFF047857) : const Color(0xFFC81E1E)))),
        ]),
      );

  @override
  Widget build(BuildContext context) => Padding(
        key: const Key('doc-check'),
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!check.checked)
            Text('Couldn\'t identify the stamp and signature. Please check them manually.', style: const TextStyle(fontSize: 13, color: Color(0xFF92400E)))
          else ...[
            _line(check.stamp, 'Stamp found', 'No stamp found'),
            _line(check.signature, 'Signature found', 'No signature found'),
            if (check.missing && check.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(check.note, style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)))),
          ],
        ]),
      );
}
