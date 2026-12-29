import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/downloads.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_actions.dart';
import '../files/files_section.dart';
import '../orders/data/order_models.dart' show FileRule;
import 'distributor_data.dart';

/// What can be done with a Purchase Order, from its card in the list (quick buttons) and from its page.

/// The server's file rules (po_meta.receipt).
FileRule poFileRule(J? meta) {
  final types = meta?.obj('receipt').strings('types') ?? const <String>[];
  final max = meta?.obj('receipt').i('max_bytes') ?? 0;
  return FileRule(maxBytes: max > 0 ? max : 10485760, types: types.isEmpty ? const ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv', 'jpg', 'jpeg', 'png'] : types);
}

String poSize(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : '${fmtN((b / 1024).ceil().clamp(1, 1 << 30))} KB';

/// Runs [f]; a failure is shown; the list is read again afterwards.
Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() f) async {
  final m = ScaffoldMessenger.of(context);
  try {
    await f();
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
  } finally {
    if (context.mounted) ref.invalidate(poListProvider);
  }
}

/// [kind]: the file kind, 'pod' (invoice / Proof of Delivery) or 'payment'.
Future<void> poOpenFile(BuildContext context, WidgetRef ref, J p, String kind) => _run(context, ref, () async {
      final open = ref.read(openFileProvider);
      final d = await ref.read(distRepositoryProvider).download(p.i('id'), kind);
      await open(d.name, d.bytes);
    });

Future<void> poSaveFile(BuildContext context, WidgetRef ref, J p, String kind) {
  final m = ScaffoldMessenger.of(context);
  return _run(context, ref, () async {
    final files = ref.read(fileActionsProvider);
    final d = await ref.read(distRepositoryProvider).download(p.i('id'), kind);
    final ok = await files.save(Uint8List.fromList(d.bytes), d.name, d.mime.isEmpty ? 'application/octet-stream' : d.mime);
    if (ok) m.showSnackBar(SnackBar(content: Text(savedMessage(d.name))));
  });
}

/// Chooses the file (camera / photo / file), shows it to be checked, then uploads it with a progress bar.
Future<void> poUpload(BuildContext context, WidgetRef ref, J p, String kind, FileRule rule) async {
  final payment = kind == 'payment', tata = poIsTata(p);
  final send = payment ? 'payment' : (tata ? 'pod' : 'invoice');
  final repo = ref.read(distRepositoryProvider);
  final ready = await pickAndPrepare(context, ref, send, rule);
  if (ready == null || !context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Upload ${poDocName(p, kind)}'),
      content: Text('${p.s('po_no')}\n${ready.name} · ${poSize(ready.bytes.length)}${ready.note != null ? '\n\n${ready.note}' : ''}'
          '${payment || tata ? '\n\nThe Purchase Order is completed with it and the units are added to the Distributor inventory.' : ''}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(key: const Key('po-upload-ok'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Upload')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final m = ScaffoldMessenger.of(context);
  final progress = ValueNotifier<double>(0);
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(title: const Text('Uploading…'), content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, _) => LinearProgressIndicator(value: v > 0 ? v : null))),
    ),
  );
  try {
    await repo.upload(p.i('id'), send, ready.name, ready.bytes, onProgress: (s, t) => progress.value = t > 0 ? s / t : 0);
    m.showSnackBar(SnackBar(content: Text(payment ? 'Payment receipt uploaded: Purchase Order completed' : (tata ? 'Proof of Delivery uploaded: Purchase Order completed' : 'Invoice uploaded'))));
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
  } finally {
    nav.pop();
    progress.dispose();
    if (context.mounted) ref.invalidate(poListProvider);
  }
}

/// The Distributor confirms the payment with its UTR / transaction id.
Future<void> poAskPay(BuildContext context, WidgetRef ref, J p) async {
  final repo = ref.read(distRepositoryProvider);
  final m = ScaffoldMessenger.of(context);
  final done = await showDialog<bool>(context: context, builder: (_) => _PayDialog(p: p, pay: (utr) => repo.pay(p.i('id'), utr)));
  if (context.mounted) ref.invalidate(poListProvider);
  if (done == true) m.showSnackBar(const SnackBar(content: Text('Payment confirmed: now upload the payment receipt')));
}

class _PayDialog extends StatefulWidget {
  const _PayDialog({required this.p, required this.pay});
  final J p;
  final Future<Object?> Function(String utr) pay;
  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  final utr = TextEditingController();
  String? err;
  bool busy = false;

  @override
  void dispose() {
    utr.dispose();
    super.dispose();
  }

  Future<void> _ok() async {
    if (utr.text.trim().isEmpty) {
      setState(() => err = 'Enter the UTR id or transaction id.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.pay(utr.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          err = ErrorView.messageOf(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Confirm payment'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Enter the UTR id or transaction id of the payment. It is recorded in the Purchase Order history.'),
          const SizedBox(height: 10),
          Text('Total amount', style: Theme.of(context).textTheme.bodySmall),
          Text(rupees(widget.p.n('amount')), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(
            key: const Key('po-utr'),
            controller: utr,
            maxLength: 40,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: 'UTR id or transaction id (required)', errorText: err, errorMaxLines: 3, border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(key: const Key('po-pay-ok'), onPressed: busy ? null : _ok, child: const Text('✓ Confirm payment')),
        ],
      );
}
