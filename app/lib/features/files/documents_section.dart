import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/common.dart';
import '../orders/data/order_models.dart';
import '../orders/data/orders_repository.dart';

/// What the app does with a document's PDF: show it, share it, save it. Replaced in tests (they need the phone's PDF engine and share sheet).
class DocActions {
  const DocActions({required this.viewer, required this.share, required this.save});
  final Widget Function(Uint8List pdf, String name) viewer;
  final Future<void> Function(Uint8List pdf, String name, Rect? origin) share;

  /// The phone's "save as" dialog; false when the user cancelled it.
  final Future<bool> Function(Uint8List pdf, String name) save;
}

final docActionsProvider = Provider<DocActions>(
  (ref) => DocActions(
    viewer: (pdf, name) => PdfPreview(
      key: const Key('pdf-preview'),
      build: (_) async => pdf,
      pdfFileName: name,
      useActions: false,
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      loadingWidget: const LoadingView(),
      onError: (_, e) => ErrorView(message: 'This phone could not show the PDF ($e). Use Share or Save to open it in another app.'),
    ),
    share: (pdf, name, origin) => Printing.sharePdf(bytes: pdf, filename: name, bounds: origin),
    save: (pdf, name) async => await FilePicker.saveFile(fileName: name, bytes: pdf, mimeType: 'application/pdf', dialogTitle: 'Save $name') != null,
  ),
);

/// The PDF of one document of one order. Kept while the screen is open; made again by the server each time it is opened.
final documentProvider = FutureProvider.autoDispose.family<Download, (int, String)>((ref, k) => ref.watch(ordersRepositoryProvider).document(k.$1, k.$2));

String docTitle(String doc) => doc == 'invoice' ? 'Tax Invoice' : 'Sales Order';

/// The Sales Order and the generated Tax Invoice of an approved order, for the users the server allows (can.sales_order / can.tax_invoice,
/// the web's buttons). An uploaded Tax Invoice is in the Files section instead.
class DocumentsSection extends StatelessWidget {
  const DocumentsSection({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    if (!o.can.salesOrder && !o.can.taxInvoice && !o.can.editInvoice) return const SizedBox.shrink();
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    Widget row(String doc, String? number) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.picture_as_pdf_outlined, size: 22, color: Color(0xFFB91C1C)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(docTitle(doc), style: const TextStyle(fontWeight: FontWeight.w600)),
                if ((number ?? '').isNotEmpty) Text(number!, style: sub),
              ],
            ),
          ),
          TextButton.icon(
            key: Key('doc-open-$doc'),
            onPressed: () => context.push('/order/${o.id}/doc/$doc'),
            icon: const Icon(Icons.visibility_outlined, size: 18),
            label: const Text('View'),
          ),
        ],
      ),
    );
    return Card(
      key: const Key('documents'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Documents', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            if (o.can.salesOrder) row('so', o.voucherNo),
            if (o.can.taxInvoice) row('invoice', o.invoiceNo ?? o.voucherNo),
            if (o.can.editInvoice)   // the web's "Edit invoice" (✎ once it has been corrected)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('doc-edit-invoice'),
                  onPressed: () => context.push('/order/${o.id}/invoice'),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(o.invoiceEdits != null ? 'Edit invoice ✎' : 'Edit invoice'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One document: the PDF as the web shows it, with Share (WhatsApp, e-mail, Drive...) and Save (the phone's "save as").
class DocumentScreen extends ConsumerStatefulWidget {
  const DocumentScreen({super.key, required this.orderId, required this.doc});
  final int orderId;
  final String doc;

  @override
  ConsumerState<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends ConsumerState<DocumentScreen> {
  final _shareKey = GlobalKey();
  bool _busy = false;

  Future<void> _do(Future<String?> Function(Uint8List pdf, String name) f, Download d) async {
    final m = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final done = await f(Uint8List.fromList(d.bytes), d.name);
      if (done != null) m.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Could not finish: ${ErrorView.messageOf(e)}')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Rect? _origin() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size; // iPad: where the share popover points
  }

  @override
  Widget build(BuildContext context) {
    final k = (widget.orderId, widget.doc);
    final a = ref.watch(documentProvider(k));
    final d = a.value;
    final actions = ref.watch(docActionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(docTitle(widget.doc)),
        actions: [
          if (d != null) ...[
            IconButton(
              key: _shareKey,
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share),
              onPressed: _busy
                  ? null
                  : () => _do((pdf, name) async {
                      await actions.share(pdf, name, _origin());
                      return null;
                    }, d),
            ),
            IconButton(
              key: const Key('doc-save'),
              tooltip: 'Save',
              icon: const Icon(Icons.download_outlined),
              onPressed: _busy ? null : () => _do((pdf, name) async => await actions.save(pdf, name) ? '$name saved' : null, d),
            ),
          ],
        ],
      ),
      body: d != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(d.name, key: const Key('doc-name'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                  ),
                ),
                Expanded(child: actions.viewer(Uint8List.fromList(d.bytes), d.name)),
              ],
            )
          : a.hasError
          ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(documentProvider(k)))
          : const LoadingView(label: 'Preparing PDF…'),
    );
  }
}
