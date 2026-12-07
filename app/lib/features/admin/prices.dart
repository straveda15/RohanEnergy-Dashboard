import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

final pricesFormProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(adminRepositoryProvider).pricesForm());

/// What a browser's number box keeps of a typed text: a valid number, else nothing (the web's price boxes are number boxes).
String numberBoxValue(String v) {
  final ok = RegExp(r'^-?(\d+(\.\d+)?|\.\d+)([eE][-+]?\d+)?$').hasMatch(v) && (double.tryParse(v)?.isFinite ?? false);
  return ok ? v : '';
}

/// Set prices (orders.js openPrices / the Inventory page's ratesCard, savePrices): the DLP per EA (incl. GST) and GST % of every product. The server
/// turns the DLP into the rate before GST and checks everything.
class PricesEditor extends ConsumerStatefulWidget {
  const PricesEditor({super.key, required this.form, required this.card, required this.onSaved});
  final J form;
  final bool card; // the Inventory page's card (else the Set prices screen)
  final VoidCallback onSaved;
  @override
  ConsumerState<PricesEditor> createState() => _PricesEditorState();
}

class _PricesEditorState extends ConsumerState<PricesEditor> {
  late List<({String item, int pid, String? perCan, String dlp, String gst})> rows = _rows(widget.form);
  Map<String, String> errors = const {};
  String? message;
  bool busy = false;

  static List<({String item, int pid, String? perCan, String dlp, String gst})> _rows(J f) => [
    for (final p in f.list('prices')) (item: p.s('item'), pid: p.i('pid'), perCan: p.sn('per_can'), dlp: p.s('dlp'), gst: p.s('gst')),
  ];

  @override
  void didUpdateWidget(PricesEditor old) {
    super.didUpdateWidget(old);
    if (old.form != widget.form) rows = _rows(widget.form);
  }

  Future<void> _save() async {
    setState(() {
      busy = true;
      errors = const {};
      message = null;
    });
    final m = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).savePrices([for (final r in rows) (item: r.item, dlp: numberBoxValue(r.dlp.trim()), gst: numberBoxValue(r.gst.trim()))]);
      ref.invalidate(ordersMetaProvider);
      m.showSnackBar(SnackBar(content: Text(widget.card ? 'Rates saved' : 'Prices saved')));
      if (mounted) setState(() => busy = false);
      widget.onSaved();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          errors = e.fields;
          message = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.form.obj('last');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var k = 0; k < rows.length; k++)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(rows[k].item, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (widget.card && rows[k].perCan != null) Hint(rows[k].perCan!),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SyncField(
                        key: Key('price-dlp-${rows[k].item}'),
                        label: 'DLP per EA (₹, incl. GST)${widget.card ? '' : ' *'}',
                        hint: 'Required',
                        value: rows[k].dlp,
                        decimal: true,
                        error: errors['rate_${rows[k].pid}'],
                        onChanged: (v) => rows[k] = (item: rows[k].item, pid: rows[k].pid, perCan: rows[k].perCan, dlp: v, gst: rows[k].gst),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 110,
                      child: SyncField(
                        key: Key('price-gst-${rows[k].item}'),
                        label: 'GST %${widget.card ? '' : ' *'}',
                        hint: 'Required',
                        value: rows[k].gst,
                        decimal: true,
                        error: errors['gst_${rows[k].pid}'],
                        onChanged: (v) => rows[k] = (item: rows[k].item, pid: rows[k].pid, perCan: rows[k].perCan, dlp: rows[k].dlp, gst: v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (message != null) ErrText(message!, key: const Key('prices-error')),
        Hint(
          widget.card
              ? (last.has('by') ? 'Last changed by ${last.s('by')} on ${fmtDateTime(last.s('at'))}' : 'Not set yet.')
              : (last.has('by') ? 'Last changed by ${last.s('by')} · ${fmtDayMonth(last.s('at'))}' : ''),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(key: Key(widget.card ? 'rates-save' : 'prices-save'), onPressed: busy ? null : _save, child: Text(widget.card ? 'Save rates' : 'Save prices')),
        ),
      ],
    );
  }
}

/// The Set prices screen (New Order's "₹ Set prices & GST %").
class PricesScreen extends ConsumerWidget {
  const PricesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(pricesFormProvider);
    final meta = ref.watch(ordersMetaProvider).value;
    final f = a.value;
    final hpcl = meta?.me.kind == 'hpcl';
    return Scaffold(
      appBar: AppBar(title: const Text('Set prices')),
      body: f == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(pricesFormProvider)) : const LoadingView())
          : ListView(
              key: const Key('prices-list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Note(
                  'The price is the DLP: per EA (one pack: the 20 L bucket or the 5 L can), including GST (e.g. 1,652 for HP DEF - 1X20L at 18% GST; the GST part is shown '
                  'separately on the documents). It is printed on the Sales Order when an order is approved, so a later change does not alter orders that are already approved. '
                  'These prices are shared by all Rohan Energy officers${hpcl
                      ? ' and HPCL officers'
                      : f.b('hpcl_may_edit')
                      ? ' (HPCL officers may also change them)'
                      : ''}. '
                  'Price and GST % are mandatory for every product — an order cannot be submitted to HPCL until they are set.',
                ),
                PricesEditor(
                  form: f,
                  card: false,
                  onSaved: () {
                    ref.invalidate(pricesFormProvider);
                    if (context.canPop()) context.pop();
                  },
                ),
              ],
            ),
    );
  }
}
