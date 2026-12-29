import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/downloads.dart';
import '../../core/util/format.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import '../orders/data/order_detail_provider.dart';
import '../orders/data/order_models.dart';
import '../orders/data/orders_repository.dart';
import '../orders/presentation/order_labels.dart';
import 'file_actions.dart';
import 'doc_check.dart';
import 'file_source.dart';
import 'upload_prep.dart';

/// Opens a downloaded file with the phone's own viewer (PDF, image, Excel...). Replaced in tests.
final openFileProvider = Provider<Future<void> Function(String name, List<int> bytes)>((ref) => (name, bytes) async {
      final dir = await getTemporaryDirectory();
      final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
      final f = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}-$safe');
      await f.writeAsBytes(bytes, flush: true);
      final r = await OpenFilex.open(f.path);
      if (r.type != ResultType.done) throw ApiException(r.type == ResultType.noAppToOpen ? 'No app on this phone can open this file.' : r.message);
    });

/// The files of an approved order (payment receipt, Proof of Delivery, Tax Invoice): open them, and upload when the server allows it now.
class FilesSection extends ConsumerWidget {
  const FilesSection({super.key, required this.order, required this.meta, required this.onChanged});
  final Order order;
  final OrdersMeta? meta;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    if (o.status != 'approved') return const SizedBox.shrink();
    final c = o.can;
    final payStep = meta?.perms.paymentStep ?? true;
    final delivered = o.deliveryStage == 'delivered';
    String? podWait;
    // Tata Motors goods have their own order: Proof of Delivery -> Confirm payment -> Payment receipt (the receipt completes the order).
    // HP DEF only orders keep: Confirm payment -> Payment receipt -> Proof of Delivery (completes the order).
    final payDone = !payStep || o.pay?.status == 'confirmed';
    if (o.pod == null && !c.uploadPod && !delivered) {
      podWait = o.tataFlow
          ? 'Waiting for the Rohan Energy officer to upload the Proof of Delivery.'
          : !payDone
              ? 'Confirm the payment first (UTR / transaction id) — the Proof of Delivery comes after it.'
              : !o.hasReceipt
                  ? 'Upload the payment receipt first — the Proof of Delivery comes after it.'
                  : 'Waiting for the Rohan Energy officer to upload the Proof of Delivery.';
    }
    String? recWait;
    if (o.receipt == null && !c.uploadReceipt && !delivered) {
      recWait = o.tataFlow && !o.hasPod
          ? 'Upload the Proof of Delivery first — on this order the payment receipt comes after it.'
          : o.tataFlow && !payDone
              ? 'Confirm the payment first (UTR / transaction id) — on this order the payment receipt comes after it.'
              : 'Waiting for the Rohan Energy or HPCL officer to upload the payment receipt.';
    } else if (o.receipt == null && c.uploadReceipt && nextStep(o) != 'payment') {
      recWait = 'Confirm the payment first (above) — the payment receipt comes after it.';
    }
    return Card(
      key: const Key('files'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Files', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          _FileRow(
            kind: 'payment',
            title: 'Payment receipt',
            file: o.receipt,
            canUpload: c.uploadReceipt && o.receipt != null,
            order: o,
            meta: meta,
            onChanged: onChanged,
            waiting: recWait,
          ),
          _FileRow(kind: 'pod', title: 'Proof of Delivery', file: o.pod, canUpload: c.uploadPod && o.pod != null, order: o, meta: meta, onChanged: onChanged, waiting: podWait),
          if (o.invoiceFile != null || c.uploadInvoice)
            _FileRow(kind: 'invoice', title: 'Tax Invoice (uploaded)', file: o.invoiceFile, canUpload: c.uploadInvoice, order: o, meta: meta, onChanged: onChanged),
        ]),
      ),
    );
  }
}

class _FileRow extends ConsumerStatefulWidget {
  const _FileRow({
    required this.kind,
    required this.title,
    required this.file,
    required this.canUpload,
    required this.order,
    required this.meta,
    required this.onChanged,
    this.waiting,
  });
  final String kind, title;
  final OrderFile? file;
  final bool canUpload;
  final Order order;
  final OrdersMeta? meta;
  final VoidCallback onChanged;
  final String? waiting;

  @override
  ConsumerState<_FileRow> createState() => _FileRowState();
}

class _FileRowState extends ConsumerState<_FileRow> {
  bool _busy = false;

  Future<void> _open() async {
    final m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final d = await ref.read(ordersRepositoryProvider).download(widget.order.id, widget.kind);
      await ref.read(openFileProvider)(d.name, d.bytes);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() async {
    final m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final d = await ref.read(ordersRepositoryProvider).download(widget.order.id, widget.kind);
      final ok = await ref.read(fileActionsProvider).save(Uint8List.fromList(d.bytes), d.name, d.mime.isEmpty ? 'application/octet-stream' : d.mime);
      if (ok) m.showSnackBar(SnackBar(content: Text(savedMessage(d.name))));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload({String? from}) => uploadOrderFile(context, ref, widget.order, widget.meta, widget.kind, onChanged: widget.onChanged, from: from);

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w600))),
          if (_busy) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        if (f != null) ...[
          Text(f.name, key: Key('file-name-${widget.kind}')),
          Text('${_size(f.size)}${f.uploadedByName != null ? ' · ${f.uploadedByName}' : ''}${f.createdAt != null ? ' · ${f.createdAt}' : ''}', style: sub),
        ],
        if (widget.waiting != null) Text(widget.waiting!, key: Key('file-wait-${widget.kind}'), style: sub),
        Wrap(spacing: 8, children: [
          if (f != null) TextButton.icon(key: Key('file-open-${widget.kind}'), onPressed: _busy ? null : _open, icon: const Icon(Icons.open_in_new, size: 18), label: const Text('Open')),
          if (f != null) IconButton(key: Key('file-download-${widget.kind}'), tooltip: 'Download', onPressed: _busy ? null : _download, icon: const Icon(Icons.download_outlined, size: 20)),
          if (widget.canUpload && widget.kind != 'invoice')
            OutlinedButton.icon(
              key: Key('file-camera-${widget.kind}'),
              onPressed: _busy ? null : () => _upload(from: 'camera'),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Take photo'),
            ),
          if (widget.canUpload)
            OutlinedButton.icon(
              key: Key('file-upload-${widget.kind}'),
              onPressed: _busy ? null : _upload,
              icon: const Icon(Icons.upload_file, size: 18),
              label: Text(f == null ? 'Upload' : 'Replace'),
            ),
        ]),
      ]),
    );
  }
}

String _size(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : '${fmtN((b / 1024).ceil())} KB';

/// The step waiting for a file, at the top of the order page: the camera and the phone's files, one tap each.
class UploadStep extends ConsumerWidget {
  const UploadStep({super.key, required this.order, required this.meta, required this.onChanged});
  final Order order;
  final OrdersMeta? meta;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    if (o.status != 'approved') return const SizedBox.shrink();
    final next = nextStep(o);
    final steps = [
      if (next == 'payment') ('payment', 'Upload the payment receipt'),
      if (next == 'pod') ('pod', 'Upload the Proof of Delivery'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (kind, title) in steps)
        Card(
          key: Key('step-$kind'),
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (kind == 'pod') ...const [
                SizedBox(height: 2),
                Text('The stamp and signature are checked before it is sent.', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
              ],
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    key: Key('step-camera-$kind'),
                    onPressed: () => uploadOrderFile(context, ref, o, meta, kind, onChanged: onChanged, from: 'camera'),
                    icon: const Icon(Icons.photo_camera, size: 18),
                    label: const Text('Take photo'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('step-upload-$kind'),
                    onPressed: () => uploadOrderFile(context, ref, o, meta, kind, onChanged: onChanged),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('From phone'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

/// Pick (or photograph) a file for an order's payment receipt / Proof of Delivery / Tax Invoice, check it, confirm and send it.
/// [from] 'camera' opens the camera straight away.
Future<void> uploadOrderFile(BuildContext context, WidgetRef ref, Order order, OrdersMeta? meta, String kind, {required VoidCallback onChanged, String? from}) async {
  final rule = kind == 'pod' ? (meta?.pod ?? const FileRule()) : (meta?.receipt ?? const FileRule());
  final what = kind == 'pod' ? 'Proof of Delivery' : (kind == 'payment' ? 'payment receipt' : 'tax invoice');
  final replaces = kind == 'payment' ? order.receipt?.name : (kind == 'invoice' ? order.invoiceFile?.name : null);
  var source = from;
  while (true) {
    if (!context.mounted) return;
    final ready = await pickAndPrepare(context, ref, kind, rule, from: source);
    if (ready == null || !context.mounted) return;
    final check = kind == 'pod' ? await checkWithProgress(context, ref, kind, ready) : null; // only the Proof of Delivery is checked
    if (!context.mounted) return;
    final missing = check?.missing ?? false;
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Upload $what'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${ready.name} · ${_size(ready.bytes.length)}${ready.note != null ? '\n\n${ready.note}' : ''}'
                '${replaces != null ? '\n\nIt replaces $replaces.' : ''}'
                '${kind == 'pod' ? '\n\nUploading the Proof of Delivery confirms the delivery.' : ''}'),
            if (check != null) DocCheckResult(check),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          if (missing) TextButton(key: const Key('upload-retake'), onPressed: () => Navigator.pop(ctx, 'again'), child: const Text('Retake')),
          FilledButton(key: const Key('upload-ok'), onPressed: () => Navigator.pop(ctx, 'send'), child: Text(missing ? 'Upload anyway' : 'Upload')),
        ],
      ),
    );
    if (!context.mounted) return;
    if (answer == 'again') {
      source = null; // the camera or the files, as they choose
      continue;
    }
    if (answer != 'send') return;
    await sendWithRetry(context, ref, order, kind, ready);
    onChanged();
    return;
  }
}

/// Camera / photo / file, then the app's checks. Null = cancelled, or refused (the reason is shown).
Future<ReadyFile?> pickAndPrepare(BuildContext context, WidgetRef ref, String kind, FileRule rule, {String? from}) async {
  final source = ref.read(fileSourceProvider);
  final choice = from ?? await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(key: const Key('src-camera'), leading: const Icon(Icons.photo_camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, 'camera')),
      ListTile(key: const Key('src-gallery'), leading: const Icon(Icons.photo_library), title: const Text('Choose a photo'), onTap: () => Navigator.pop(ctx, 'gallery')),
      ListTile(
        key: const Key('src-file'),
        leading: const Icon(Icons.description),
        title: const Text('Choose a file'),
        subtitle: Text(rule.types.map((t) => t.toUpperCase()).join(', ')),
        onTap: () => Navigator.pop(ctx, 'file'),
      ),
      if (kind == 'pod') const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('A photo of the Proof of Delivery is sent as a PDF.')),
    ]),
  );
  if (choice == null || !context.mounted) return null;
  try {
    final picked = switch (choice) {
      'camera' => await source.camera(),
      'gallery' => await source.gallery(),
      _ => await source.document(rule.types),
    };
    if (picked == null) return null;
    return await prepareUpload(kind, picked, rule);
  } on AccessDenied catch (e) {
    if (context.mounted) await _tell(context, 'Not allowed', e.message, settings: true);
  } on UploadRefused catch (e) {
    if (context.mounted) await _tell(context, 'This file cannot be uploaded', e.message);
  }
  return null;
}

Future<void> _tell(BuildContext context, String title, String msg, {bool settings = false}) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('file-refused'),
        title: Text(title),
        content: Text(msg),
        actions: [
          if (settings && Platform.isIOS) TextButton(onPressed: () => launchUrl(Uri.parse('app-settings:')), child: const Text('Open Settings')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );

/// Uploads with a progress bar. When the connection breaks, the order is read again: if the server has the file already, it is done;
/// otherwise the user can try again (nothing half-saved: the server only keeps a file it received completely).
Future<bool> sendWithRetry(BuildContext context, WidgetRef ref, Order order, String kind, ReadyFile f) async {
  final repo = ref.read(ordersRepositoryProvider);
  final m = ScaffoldMessenger.of(context);
  final detail = ref.read(orderDetailProvider(order.id).notifier);
  while (true) {
    if (!context.mounted) return false;
    final progress = ValueNotifier<double>(0);
    final nav = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const Key('upload-progress'),
          title: const Text('Uploading…'),
          content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, _) => LinearProgressIndicator(value: v > 0 ? v : null)),
        ),
      ),
    );
    String? problem;
    Order? saved;
    try {
      saved = await repo.uploadFile(order.id, kind, f.name, f.bytes, onProgress: (s, t) => progress.value = t > 0 ? s / t : 0);
    } on ApiException catch (e) {
      problem = e.message;
      if (e.kind == ApiErrorKind.network || e.kind == ApiErrorKind.timeout || (kind == 'pod' && e.status == 409)) {
        // did it reach the server before the connection broke? (a second POD is refused with 409)
        try {
          final now = await repo.get(order.id);
          final have = switch (kind) { 'pod' => now.pod, 'invoice' => now.invoiceFile, _ => now.receipt };
          if (have != null && have.name == f.name && have.size == f.bytes.length) {
            problem = null;
            saved = now;
          }
        } catch (_) {}
        if (problem != null && (e.kind == ApiErrorKind.network || e.kind == ApiErrorKind.timeout)) {
          problem = 'The upload did not complete (${e.message}) Nothing was saved. Try again when the connection is back.';
        }
      }
    } finally {
      nav.pop();
      progress.dispose();
      ref.invalidate(orderListProvider);
      ref.invalidate(ordersMetaProvider);
    }
    if (problem == null) {
      if (saved != null) detail.show(saved);
      m.showSnackBar(SnackBar(content: Text(kind == 'pod' ? 'Proof of Delivery uploaded: delivery confirmed' : '${f.name} uploaded')));
      return true;
    }
    if (!context.mounted) return false;
    final again = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('upload-failed'),
        title: const Text('Upload failed'),
        content: Text(problem!),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Close')),
          FilledButton(key: const Key('upload-retry'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Try again')),
        ],
      ),
    );
    if (again != true) return false;
  }
}
