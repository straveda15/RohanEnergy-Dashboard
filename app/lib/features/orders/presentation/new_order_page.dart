import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/util/format.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/session_controller.dart';
import '../application/new_order_controller.dart';
import '../application/order_list_controller.dart';
import '../data/order_models.dart';
import '../data/orders_repository.dart';
import 'sap_pick_list.dart';
import 'sap_search_sheet.dart';

/// New Order (and editing one of your drafts). The figures on this page (FOC, EA, litres, rate, amount, totals, minimums) are the server's:
/// every change is sent to orders.php "quote" and its answer is shown.
class NewOrderPage extends ConsumerStatefulWidget {
  const NewOrderPage({super.key});

  @override
  ConsumerState<NewOrderPage> createState() => _NewOrderPageState();
}

class _NewOrderPageState extends ConsumerState<NewOrderPage> {
  final _sap = TextEditingController();
  final _remarks = TextEditingController();
  final _scroll = ScrollController();
  final _qty = <int, TextEditingController>{};

  @override
  void dispose() {
    _sap.dispose();
    _remarks.dispose();
    _scroll.dispose();
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  NewOrderController get _c => ref.read(newOrderProvider.notifier);

  /// Keeps the text boxes in step when the form is filled from outside (a draft opened, a reset, a SAP code picked).
  void _sync(OrderFormState s) {
    void set(TextEditingController c, String v) {
      if (c.text != v) {
        c.value = TextEditingValue(
          text: v,
          selection: TextSelection.collapsed(offset: v.length),
        );
      }
    }

    set(_sap, s.sapCode);
    set(_remarks, s.remarks);
    final keys = s.lines.map((l) => l.key).toSet();
    _qty.removeWhere((k, c) {
      if (keys.contains(k)) return false;
      c.dispose();
      return true;
    });
    for (final l in s.lines) {
      set(_qty.putIfAbsent(l.key, TextEditingController.new), l.qtyText);
    }
  }

  Future<void> _save(bool submit) async {
    FocusScope.of(context).unfocus();
    final q = await _c.prepare(submit: submit);
    if (q == null || !mounted) return;
    if (submit) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit for approval'),
          content: Text(
            'The order will be sent for approval to ${q.approversText} — any one of them decides it. '
            '${q.finalOnSubmit ? 'You cannot edit it once it is submitted (if it is rejected it comes back to you to correct).' : 'You can still edit it until it is decided.'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm-submit'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit order'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final done = await _c.commit(submit: submit, q: q);
    if (done == null || !mounted) return;
    ref.invalidate(myDraftsProvider);
    ref.invalidate(orderListProvider);
    ref.invalidate(ordersMetaProvider);
    await showDialog<void>(
      context: context,
      builder: (_) => _SavedDialog(done),
    );
    await _c.reset();
  }

  Future<void> _pickItem(OrderFormState s) async {
    FocusScope.of(context).unfocus(); // the keyboard would squeeze the list
    final used = s.lines.map((l) => l.item).toSet();
    final free = s.meta!.products.where((p) => !used.contains(p.name)).toList();
    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            title: Text(
              'Add item',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          for (final brand in {for (final p in free) p.brandName}) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(brand, style: Theme.of(ctx).textTheme.labelLarge),
            ),
            for (final p in free.where((p) => p.brandName == brand))
              ListTile(
                key: Key('pick-${p.name}'),
                title: Text(p.name),
                subtitle: Text(
                  [
                    if (p.perCarton > 1)
                      'Ordered in cartons of ${p.perCarton} cans',
                    if (s.meta!.stockEnabled) _availText(s.meta!, p.name),
                  ].join(' · '),
                ),
                onTap: () => Navigator.pop(ctx, p.name),
              ),
          ],
        ],
      ),
    );
    if (picked != null) _c.addItem(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(newOrderProvider);
    if (s.meta == null) {
      return s.loadError != null
          ? ErrorView(
              message: ErrorView.messageOf(s.loadError!),
              onRetry: _c.load,
            )
          : const LoadingView();
    }
    _sync(s);
    final q = s.quote;
    final me = s.meta!.me;
    final isHp = me.kind == 'hpcl' || me.hsuper;
    final noPrice = s.meta!.prices
        .where((p) => p.rate == null || !p.gstSet)
        .map((p) => p.item)
        .toList();
    final err = s.fieldErrors;
    final user =
        (ref.watch(sessionProvider).value as AuthSignedIn?)
            ?.session
            .user
            .username ??
        me.username;

    return ListView(
      key: const Key('new-order-list'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _DraftsSection(username: user, editingId: s.orderId),
        // (the web's "₹ Set prices & GST %" button is gone: the price is the DLP on the FOC page, or typed on the line by who may)
        if (s.meta!.appCaps.bulk && s.isNew)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (s.meta!.appCaps.bulk && s.isNew)
                FilledButton.tonal(key: const Key('open-bulk'), onPressed: () => context.push('/bulk'), child: const Text('⬆ Bulk order (Excel)')),
            ]),
          ),
        if (!s.isNew)
          _Note(
            key: const Key('editing-draft'),
            color: const Color(0xFFE1EFFE),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.editStatus == 'draft'
                        ? 'Editing draft ${s.ref}'
                        : 'Editing order ${s.ref} (${s.editStatus == 'pending' ? 'pending approval' : 'rejected'})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(onPressed: _c.reset, child: const Text('New order')),
              ],
            ),
          ),
        if (q != null && q.approversText.isNotEmpty)
          InfoNote(
            isHp
                ? 'Save the order as a draft and submit it when it is ready. Once submitted it goes to ${q.approversText} — any one of them decides it.'
                : 'This order will be sent for approval to ${q.approversText} (the zone follows from the SAP code) — any one of them decides it. You can edit it until it is decided.',
            margin: const EdgeInsets.only(top: 8),
          ),
        if (noPrice.isNotEmpty)
          _Note(
            color: const Color(0xFFFEF3C7),
            child: Text(
              isHp
                  ? 'The price and GST % of ${noPrice.join(', ')} have not been set yet, so an order containing it cannot be placed. Please contact Rohan Energy.'
                  : 'Price and GST % are mandatory but not set for ${noPrice.join(', ')}. Set them on the FOC page (the DLP incl. GST is the price) — orders cannot be submitted to HPCL until they are set (drafts can still be saved).',
            ),
          ),

        // order date
        _Section(
          title: 'Order date',
          child: _DateField(
            s: s,
            onPick: _c.setDate,
            error: err['date'] ?? q?.dateError,
          ),
        ),

        // SAP code and outlet
        _Section(
          title: 'SAP code *',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('order-sap'),
                controller: _sap,
                readOnly: q?.sapFixed ?? false,
                keyboardType: TextInputType.number,
                maxLength: 12,
                onChanged: _c.setSap,
                decoration: InputDecoration(
                  hintText: 'e.g. 41044372',
                  counterText: '',
                  border: const OutlineInputBorder(),
                  errorText:
                      err['sap_code'] ??
                      (s.sapCode.length >= 6 ? q?.sapError : null),
                  errorMaxLines: 4,
                  suffixIcon: (q?.sapFixed ?? false)
                      ? null
                      : IconButton(
                          key: const Key('order-sap-search'),
                          tooltip: 'Find a SAP number',
                          icon: const Icon(Icons.search),
                          onPressed: () async {
                            final code = await showSapSearch(context);
                            if (code != null) _c.setSap(code);
                          },
                        ),
                ),
              ),
              if (q?.outlet != null) _OutletCard(q!.outlet!),
            ],
          ),
        ),

        // items
        _Section(
          title: 'Order items',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = 0; k < s.lines.length; k++)
                _LineCard(
                  key: Key('line-${s.lines[k].item}'),
                  line: s.lines[k],
                  product: s.meta!.products
                      .where((p) => p.name == s.lines[k].item)
                      .firstOrNull,
                  quote:
                      (q != null &&
                          k < q.lines.length &&
                          q.lines[k].item == s.lines[k].item)
                      ? q.lines[k]
                      : null,
                  controller: _qty[s.lines[k].key]!,
                  error: err['item_$k'],
                  showErrors: s.showErrors,
                  stockEnabled: s.meta!.stockEnabled,
                  rateFoc: s.meta!.rateFoc,
                  onQty: (v) => _c.setQty(s.lines[k].key, v),
                  onFoc: (v) => _c.setFoc(s.lines[k].key, v),
                  onFinal: (v) => _c.setFinal(s.lines[k].key, v),
                  onGst: (v) => _c.setGst(s.lines[k].key, v),
                  onRemove: () => _c.removeLine(s.lines[k].key),
                ),
              if (s.lines.length < s.meta!.products.length)
                OutlinedButton.icon(
                  key: const Key('add-item'),
                  onPressed: () => _pickItem(s),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                ),
              if (err['items'] != null)
                _ErrorText(err['items']!, key: const Key('items-error')),
            ],
          ),
        ),

        if (q != null && s.lines.isNotEmpty)
          _TotalsCard(q.totals, quoting: s.quoting),

        _Section(
          title: 'Remarks (optional)',
          child: TextField(
            key: const Key('order-remarks'),
            controller: _remarks,
            maxLength: 500,
            maxLines: 2,
            onChanged: _c.setRemarks,
            decoration: InputDecoration(
              hintText: isHp
                  ? 'Delivery instructions, notes for Rohan Energy…'
                  : 'Delivery instructions, notes for HPCL…',
              border: const OutlineInputBorder(),
            ),
          ),
        ),

        if (s.message != null) FormError(s.message),
        if (q != null && q.submitErrors.isNotEmpty && s.showErrors)
          for (final e in q.submitErrors.entries)
            if (err[e.key] == null) _ErrorText(e.value),
        const SizedBox(height: 12),
        // as on the web: a pending order is only saved (it stays pending); a rejected one is saved or resubmitted
        Row(
          children: [
            Expanded(
              child:
                  (s.editStatus == 'pending'
                  ? FilledButton.new
                  : OutlinedButton.new)(
                    key: const Key('save-draft'),
                    onPressed: s.saving ? null : () => _save(false),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        s.isNew || s.editStatus == 'draft'
                            ? 'Save as draft'
                            : 'Save changes',
                      ),
                    ),
                  ),
            ),
            if (s.editStatus != 'pending') ...[
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('submit-order'),
                  onPressed: s.saving ? null : () => _save(true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: s.saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            s.editStatus == 'rejected'
                                ? 'Resubmit for approval →'
                                : 'Submit for approval →',
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
        // the web's list below the form; an outlet's own login has only its own SAP number
        if (!(q?.sapFixed ?? false) && me.sapCode.isEmpty)
          SapPickList(
            selected: s.sapCode,
            onPick: (code) {
              FocusScope.of(context).unfocus();
              _c.setSap(code);
              if (code.isNotEmpty) _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
            },
          ),
      ],
    );
  }
}

String _availText(OrdersMeta m, String item) {
  final a = m.stock.where((s) => s.item == item).firstOrNull?.ea;
  return a == null ? 'Available: no limit' : 'Available: ${fmtN(a)} EA';
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.error,
        fontSize: 13,
      ),
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.s, required this.onPick, this.error});
  final OrderFormState s;
  final ValueChanged<String> onPick;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final q = s.quote;
    final date = s.date ?? q?.date ?? '';
    final editable = q?.dateEditable ?? false;
    return InputDecorator(
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        errorText: error,
        helperText: editable
            ? 'Today by default. Only the Super Admin can change the order date.'
            : null,
        suffixIcon: editable
            ? const Icon(Icons.calendar_today, size: 18)
            : null,
      ),
      child: InkWell(
        key: const Key('order-date'),
        onTap: !editable
            ? null
            : () async {
                final now = DateTime.now();
                final init = DateTime.tryParse(date) ?? now;
                final d = await showDatePicker(
                  context: context,
                  initialDate: init.isAfter(now) ? now : init,
                  firstDate: DateTime(2020),
                  lastDate: now,
                );
                if (d != null) {
                  onPick(
                    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
                  );
                }
              },
        child: Text(date.isEmpty ? '—' : fmtDate(date)),
      ),
    );
  }
}

class _OutletCard extends StatelessWidget {
  const _OutletCard(this.o);
  final QuoteOutlet o;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v) => v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    k,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(child: Text(v, style: const TextStyle(fontSize: 13))),
              ],
            ),
          );
    return Card(
      key: const Key('outlet-card'),
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              o.outlet,
              key: const Key('outlet-name'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            row('Zone', o.zone),
            row('Regional office', o.ro),
            row('State', o.state),
            row('District', o.district),
            row('Sales area', o.salesArea),
            row('Address', o.address),
            row('Phone', o.phone),
            row('Pincode', o.pincode),
            row('GSTIN', o.gstin),
          ],
        ),
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    super.key,
    required this.line,
    required this.product,
    required this.quote,
    required this.controller,
    required this.error,
    required this.showErrors,
    required this.stockEnabled,
    required this.rateFoc,
    required this.onQty,
    required this.onFoc,
    required this.onFinal,
    required this.onGst,
    required this.onRemove,
  });
  final FormLine line;
  final ProductInfo? product;
  final QuoteLine? quote;
  final TextEditingController controller;
  final String? error;
  final bool showErrors, stockEnabled, rateFoc;
  final ValueChanged<String> onQty, onFoc, onFinal, onGst;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final cartons = (product?.perCarton ?? 1) > 1;
    final unit = q?.unit ?? (cartons ? 'cartons' : 'EA');
    // the server's line error; an empty box only complains after a save attempt
    final lineErr =
        error ?? ((line.qtyText.isNotEmpty || showErrors) ? q?.error : null);
    final minErr = line.qtyText.isNotEmpty ? q?.minError : null;
    final hint = TextStyle(
      color: Theme.of(context).colorScheme.outline,
      fontSize: 12.5,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    line.item,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  key: Key('remove-${line.item}'),
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close),
                  onPressed: onRemove,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextField(
                key: Key('qty-${line.item}'),
                controller: controller,
                keyboardType: TextInputType.number,
                onChanged: onQty,
                decoration: InputDecoration(
                  labelText: 'Quantity ($unit)',
                  helperText: cartons
                      ? '1 carton = ${product!.perCarton} cans'
                      : null,
                  border: const OutlineInputBorder(),
                  errorText: lineErr ?? minErr,
                  errorMaxLines: 3,
                ),
              ),
            ),
            // Rate / FOC while placing (meta.rate_foc): blank = the FOC list and the price list; the server works out the figures
            if (q != null && (q.focEditable || (rateFoc && q.dlp != null))) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (q.focEditable)
                    Expanded(
                      child: _RfField(key: Key('foc-in-${line.item}'), label: 'FOC (EA)', hint: q.manualFoc ? null : '${q.foc}', initial: line.focText ?? '', digits: true, onChanged: onFoc),
                    ),
                  if (q.focEditable) const SizedBox(width: 8),
                  Expanded(
                    child: _RfField(key: Key('final-in-${line.item}'), label: 'Final rate (incl. GST)', hint: q.finalRate == null && q.dlp != null ? q.dlp!.toStringAsFixed(2) : null, initial: line.finalText ?? '', onChanged: onFinal),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 78, child: _RfField(key: Key('gst-in-${line.item}'), label: 'GST %', hint: q.gst, initial: line.gstText ?? '', onChanged: onGst)),
                ]),
              ),
            ],
            if (q != null && q.paid > 0) ...[
              const SizedBox(height: 8),
              if (cartons) Text('= ${fmtN(q.paid)} cans', style: hint),
              if (q.foc > 0)
                Text(
                  '+ ${fmtN(q.foc)} EA FOC (free of cost) = ${fmtN(q.ea)} EA',
                  key: Key('foc-${line.item}'),
                  style: hint.copyWith(color: const Color(0xFF047857)),
                ),
              Text('Volume: ${fmtN(q.vol)} L', style: hint),
              if (q.dlp != null)
                Text(
                  'Rate ${fmtMoney(q.dlp!)} per EA (incl. GST) · Amount ${fmtMoney(q.amount ?? 0)}',
                  key: Key('amount-${line.item}'),
                  style: hint,
                ),
            ],
            if (q != null && q.min > 0)
              Text('Minimum ${fmtN(q.min)} $unit for each item.', style: hint),
            if (stockEnabled && q != null)
              Text(
                q.available == null
                    ? 'Available: no limit'
                    : 'Available: ${fmtN(q.available!)} EA',
                style: hint,
              ),
          ],
        ),
      ),
    );
  }
}

/// A small typed box of a line (FOC, final rate, GST %): shows what the server uses (the FOC list / price list) as the hint while it is empty.
class _RfField extends StatefulWidget {
  const _RfField({super.key, required this.label, required this.initial, required this.onChanged, this.hint, this.digits = false});
  final String label, initial;
  final String? hint;
  final bool digits;
  final ValueChanged<String> onChanged;
  @override
  State<_RfField> createState() => _RfFieldState();
}

class _RfFieldState extends State<_RfField> {
  late final c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        keyboardType: widget.digits ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
        onChanged: widget.onChanged,
        decoration: InputDecoration(labelText: widget.label, hintText: widget.hint, isDense: true, border: const OutlineInputBorder()),
      );
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard(this.t, {required this.quoting});
  final QuoteTotals t;
  final bool quoting;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v, {Key? key, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(k)),
          Text(
            v,
            key: key,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    return Card(
      key: const Key('totals'),
      margin: const EdgeInsets.only(top: 16),
      color: const Color(0xFFF9FAFB),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Text('Total', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                if (quoting)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            row(
              'Quantity (incl. FOC)',
              '${fmtN(t.ea)} EA',
              key: const Key('total-ea'),
            ),
            if (t.foc > 0)
              row(
                'of which FOC (free)',
                '${fmtN(t.foc)} EA',
                key: const Key('total-foc'),
              ),
            row('Volume', '${fmtN(t.vol)} L', key: const Key('total-vol')),
            row(
              'Amount (incl. GST)',
              fmtMoney(t.amount),
              key: const Key('total-amount'),
              bold: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// The user's own drafts: open one to edit it, submit it, or delete it.
class _DraftsSection extends ConsumerWidget {
  const _DraftsSection({required this.username, required this.editingId});
  final String username;
  final int editingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(myDraftsProvider(username));
    final list = drafts.value ?? const <Order>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final c = ref.read(newOrderProvider.notifier);
    final repo = ref.read(ordersRepositoryProvider);

    Future<void> act(Future<Object?> Function() f, String Function(Object?) done) async {
      final m = ScaffoldMessenger.of(context);
      try {
        final r = await f();
        m.showSnackBar(SnackBar(content: Text(done(r))));
      } catch (e) {
        m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
      }
      ref.invalidate(myDraftsProvider);
    }

    return Card(
      key: const Key('drafts'),
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        title: Text('Your drafts (${list.length})'),
        children: [
          for (final o in list)
            ListTile(
              key: Key('draft-${o.ref}'),
              selected: o.id == editingId,
              title: Text('${o.ref} · ${o.outlet ?? o.sapCode ?? ''}'),
              subtitle: Text(
                '${fmtN(o.totalEa)} EA · ${fmtN(o.totalVol)} L · ${fmtDate(o.orderDate)}',
              ),
              onTap: () => c.openDraft(o),
              trailing: PopupMenuButton<String>(
                key: Key('draft-menu-${o.ref}'),
                onSelected: (v) async {
                  if (v == 'edit') {
                    await c.openDraft(o);
                  } else if (v == 'submit') {
                    await act(
                      () => repo.submit(o.id),
                      (r) => r is SaveResult ? submittedText(r.order, r.order2) : 'Order ${o.ref} submitted for approval',
                    );
                  } else if (v == 'delete') {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete draft'),
                        content: Text(
                          'Delete draft ${o.ref}? This cannot be undone.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            key: const Key('confirm-delete'),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await act(
                        () => repo.delete(o.id),
                        (_) => 'Draft ${o.ref} deleted',
                      );
                      if (o.id == editingId) await c.reset();
                    }
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'submit',
                    child: Text('Submit for approval'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// After a save: the order exactly as the server stored it.
class _SavedDialog extends StatelessWidget {
  const _SavedDialog(this.done);
  final SaveDone done;

  @override
  Widget build(BuildContext context) {
    final o = done.order;
    return AlertDialog(
      key: const Key('saved-dialog'),
      title: Text(
        done.submitted ? submittedText(o, done.order2) : 'Draft ${o.ref} saved',
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(o.outlet ?? o.sapCode ?? ''),
            const SizedBox(height: 8),
            for (final i in o.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${i.item}: ${fmtN(i.paid ?? i.ea)} EA${i.foc > 0 ? ' + ${fmtN(i.foc)} FOC' : ''} = ${fmtN(i.ea)} EA · ${fmtN(i.vol)} L',
                ),
              ),
            const Divider(),
            Text(
              'Total ${fmtN(o.totalEa)} EA · ${fmtN(o.totalVol)} L',
              key: const Key('saved-total'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (done.submitted && o.approversLabel.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('To be approved by ${o.approversLabel}.'),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('saved-ok'),
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
