import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import '../orders/presentation/order_detail_page.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

final invoiceFormProvider = FutureProvider.autoDispose.family<J, int>((ref, id) => ref.watch(adminRepositoryProvider).invoiceForm(id));

/// orders.js openInvoiceEdit: what is printed on the generated Tax Invoice (e-Invoice, invoice details, consignee, buyer, each item's rate and GST %).
/// Save sends every field as shown; the server keeps what differs from the generated values (the web's saveInvoiceEdit).
class InvoiceEditScreen extends ConsumerStatefulWidget {
  const InvoiceEditScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<InvoiceEditScreen> createState() => _InvoiceEditScreenState();
}

class _InvoiceEditScreenState extends ConsumerState<InvoiceEditScreen> {
  Map<String, String>? fields;
  List<({String item, String rate, String gst})>? items;
  Map<String, String> errors = const {};
  String? message;
  bool busy = false;

  void _init(J f) {
    if (fields != null) return;
    fields = {
      for (final g in f.list('groups'))
        for (final x in g.list('fields')) x.s('key'): x.s('value'),
    };
    items = [for (final i in f.list('items')) (item: i.s('item'), rate: i.s('rate'), gst: i.s('gst'))];
  }

  void _done(String text) {
    ref.invalidate(orderDetailProvider(widget.id));
    ref.invalidate(orderListProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    if (context.canPop()) context.pop();
  }

  Future<void> _run(Future<void> Function() f, J form) async {
    setState(() {
      busy = true;
      errors = const {};
      message = null;
    });
    try {
      await f();
      if (mounted) _done('Tax Invoice saved');
    } on ApiException catch (e) {
      // the web lists every field error as "Label: message" (an item's as "<item> rate" / "<item> GST %")
      final labels = {
        for (final g in form.list('groups'))
          for (final x in g.list('fields')) x.s('key'): x.s('label'),
      };
      final msgs = [for (final en in e.fields.entries) '${en.key.contains(':') ? '${en.key.split(':')[1]} ${en.key.startsWith('rate') ? 'rate' : 'GST %'}' : (labels[en.key] ?? en.key)}: ${en.value}'];
      if (mounted) {
        setState(() {
          busy = false;
          errors = e.fields;
          message = msgs.isNotEmpty ? msgs.join(' · ') : e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(invoiceFormProvider(widget.id));
    final f = a.value;
    if (f != null) _init(f);
    return Scaffold(
      appBar: AppBar(title: Text(f?.s('title') ?? 'Edit Tax Invoice')),
      body: f == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(invoiceFormProvider(widget.id))) : const LoadingView())
          : ListView(
              key: const Key('invoice-edit-list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Note(f.s('note')),
                for (final g in f.list('groups')) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 4),
                    child: Text(g.s('title'), style: Theme.of(context).textTheme.titleSmall),
                  ),
                  for (final x in g.list('fields'))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: x.s('type') == 'date'
                          ? _DateBox(
                              key: Key('ie-${x.s('key')}'),
                              label: x.s('label'),
                              value: fields![x.s('key')] ?? '',
                              error: errors[x.s('key')],
                              onChanged: (v) => setState(() => fields![x.s('key')] = v),
                            )
                          : SyncField(
                              key: Key('ie-${x.s('key')}'),
                              label: x.s('label'),
                              value: fields![x.s('key')] ?? '',
                              maxLines: x.s('type') == 'area' ? 3 : 1,
                              upper: x.s('type') == 'gstin',
                              dense: false,
                              error: errors[x.s('key')],
                              onChanged: (v) => fields![x.s('key')] = v,
                            ),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 4),
                  child: Text('Items — rate and GST %', style: Theme.of(context).textTheme.titleSmall),
                ),
                for (var k = 0; k < items!.length; k++) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(f.list('items')[k].s('label'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SyncField(
                            key: Key('ie-rate-$k'),
                            label: 'Rate (₹ per EA, before GST)',
                            value: items![k].rate,
                            decimal: true,
                            dense: false,
                            error: errors['rate:${items![k].item}'],
                            onChanged: (v) => items![k] = (item: items![k].item, rate: v, gst: items![k].gst),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 110,
                          child: SyncField(
                            key: Key('ie-gst-$k'),
                            label: 'GST %',
                            value: items![k].gst,
                            decimal: true,
                            dense: false,
                            error: errors['gst:${items![k].item}'],
                            onChanged: (v) => items![k] = (item: items![k].item, rate: items![k].rate, gst: v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (message != null) Note(message!, color: kErr, key: const Key('ie-message')),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      key: const Key('ie-save'),
                      onPressed: busy
                          ? null
                          : () => _run(
                              () => ref.read(adminRepositoryProvider).saveInvoice(widget.id, fields!, {
                                for (final i in items!) i.item: {'rate': i.rate, 'gst': i.gst},
                              }),
                              f,
                            ),
                      child: const Text('Save changes'),
                    ),
                    OutlinedButton(onPressed: () => context.pop(), child: const Text('Cancel')),
                    if (f.b('edited'))
                      TextButton(
                        key: const Key('ie-reset'),
                        onPressed: busy
                            ? null
                            : () async {
                                if (await confirmDialog(
                                  context,
                                  'Put the Tax Invoice back as generated',
                                  'All corrections made to this Tax Invoice are removed and it prints exactly as it was generated.',
                                  'Put back',
                                )) {
                                  await _run(() => ref.read(adminRepositoryProvider).resetInvoice(widget.id), f);
                                }
                              },
                        child: const Text('Put back as generated'),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// A date of the invoice (the web's date box): YYYY-MM-DD or empty.
class _DateBox extends StatelessWidget {
  const _DateBox({super.key, required this.label, required this.value, required this.onChanged, this.error});
  final String label, value;
  final String? error;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(value);
    return InputDecorator(
      decoration: InputDecoration(labelText: label, errorText: error, border: const OutlineInputBorder(), contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4)),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
              onPressed: () async {
                final now = DateTime.now();
                final p = await showDatePicker(context: context, initialDate: d ?? now, firstDate: DateTime(2000), lastDate: DateTime(now.year + 5));
                if (p != null) onChanged('${p.year.toString().padLeft(4, '0')}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}');
              },
              child: Text(d == null ? 'Choose a date' : fmtDate(value), style: TextStyle(color: d == null ? Theme.of(context).colorScheme.outline : null)),
            ),
          ),
          if (value.isNotEmpty) IconButton(tooltip: 'Clear', icon: const Icon(Icons.clear, size: 18), onPressed: () => onChanged('')),
        ],
      ),
    );
  }
}
