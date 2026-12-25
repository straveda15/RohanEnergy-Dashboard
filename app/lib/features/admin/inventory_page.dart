import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import '../distributor/dist_misc.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';
import 'prices.dart';

/// The Inventory page's data: orders.php meta (minimum, stock, products, brands) and the Set prices form, both fresh.
final inventoryProvider = FutureProvider.autoDispose<(J, J)>((ref) async {
  final r = ref.watch(adminRepositoryProvider);
  final m = await r.meta();
  final p = await r.pricesForm();
  return (m, p);
});

/// orders.js drawInventory (Rohan Energy Super Admin): minimum order quantity, rates & GST %, available quantity (stock), brands & SKUs.
class InventoryPage extends ConsumerWidget {
  const InventoryPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(inventoryProvider);
    final v = a.value;
    if (v == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(inventoryProvider)) : const LoadingView();
    final (m, p) = v;
    void reload() {
      ref.invalidate(inventoryProvider);
      ref.invalidate(ordersMetaProvider);
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(inventoryProvider),
      child: ListView(
        key: const Key('inventory-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _MinimumCard(meta: m, onSaved: reload),
          SectionCard(
            key: const Key('rates-card'),
            title: 'Rates & GST %',
            sub:
                'The DLP of each product per EA (one pack: the 20 L bucket, or one 5 L can) including GST, and its GST %. For the 1X5L enter the DLP of one can (e.g. 440) — '
                'an order of cartons is priced as cartons × 4 cans × this rate. The price is printed on a Sales Order when the order is approved, so a change does not alter orders '
                'that are already approved. Price and GST % are needed for every product before an order containing it can be submitted.',
            children: [PricesEditor(form: p, card: true, onSaved: reload)],
          ),
          _StockCard(meta: m, onSaved: reload),
          _SkuCard(meta: m, onSaved: reload),
          const DistInventoryCard(),
        ],
      ),
    );
  }
}

class _MinimumCard extends ConsumerStatefulWidget {
  const _MinimumCard({required this.meta, required this.onSaved});
  final J meta;
  final VoidCallback onSaved;
  @override
  ConsumerState<_MinimumCard> createState() => _MinimumCardState();
}

class _MinimumCardState extends ConsumerState<_MinimumCard> {
  late String ea = widget.meta.obj('min_order').s('ea'), ctn = widget.meta.obj('min_order').s('ctn');
  J? hint;
  String? eaErr, ctnErr;
  Timer? _t;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _ask() {
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 250), () async {
      try {
        final h = await ref.read(adminRepositoryProvider).minHint(ea: ea, ctn: ctn);
        if (mounted) setState(() => hint = h);
      } catch (_) {}
    });
  }

  Future<void> _save(String which) async {
    final m = ScaffoldMessenger.of(context);
    setState(() {
      busy = true;
      eaErr = ctnErr = null;
    });
    try {
      final h = await ref.read(adminRepositoryProvider).minHint(ea: ea, ctn: ctn);
      final x = h.obj(which);
      if (x.has('error')) {
        setState(() {
          busy = false;
          if (which == 'ea') {
            eaErr = x.s('error');
          } else {
            ctnErr = x.s('error');
          }
        });
        return;
      }
      final j = await ref.read(adminRepositoryProvider).setMinOrder(ea: which == 'ea' ? x['value'] : null, ctn: which == 'ctn' ? x['value'] : null);
      final v = j.obj('min_order').i(which);
      m.showSnackBar(SnackBar(content: Text(v > 0 ? 'Minimum order set to ${fmtN(v)} ${which == 'ctn' ? 'cartons' : 'EA'}' : 'Minimum order removed')));
      if (mounted) setState(() => busy = false);
      widget.onSaved();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          if (which == 'ea') {
            eaErr = e.message;
          } else {
            ctnErr = e.message;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mo = widget.meta.obj('min_order');
    Widget box(String which) {
      final isEa = which == 'ea';
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SyncField(
                    key: Key('min-$which'),
                    label: isEa ? '1X20L — minimum quantity per item (EA)' : '1X5L — minimum quantity per item (cartons)',
                    value: isEa ? ea : ctn,
                    digits: true,
                    dense: false,
                    error: isEa ? eaErr : ctnErr,
                    onChanged: (v) {
                      if (isEa) {
                        ea = v;
                      } else {
                        ctn = v;
                      }
                      _ask();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(key: Key('min-save-$which'), onPressed: busy ? null : () => _save(which), child: const Text('Save')),
              ],
            ),
            Hint(hint?.obj(which).s('hint') ?? '', key: Key('min-hint-$which')),
            Hint(
              isEa
                  ? (mo.has('at') ? 'Last changed by ${mo.s('by').isEmpty ? 'admin' : mo.s('by')} on ${fmtDateTime(mo.s('at'))}' : 'Not set yet — orders have no minimum.')
                  : (mo.has('ctn_at') ? 'Last changed by ${mo.s('ctn_by').isEmpty ? 'admin' : mo.s('ctn_by')} on ${fmtDateTime(mo.s('ctn_at'))}' : 'Not set yet — 1X5L orders have no minimum.'),
            ),
          ],
        ),
      );
    }

    return SectionCard(
      key: const Key('minimum-card'),
      title: 'Minimum order quantity',
      sub:
          'Each item of an order must reach this on its own (it is not the order\'s total). Applies to all zones. Orders already pending or approved are not affected. Set 0 for no '
          'minimum. The 20 L products (HP DEF - 1X20L, TATA MOTORS HP GENUINE DEF 20L) are counted in EA; the 5 L (1X5L) is ordered in cartons of 4 cans, so its minimum is counted in cartons.',
      children: [box('ea'), box('ctn')],
    );
  }
}

class _StockCard extends ConsumerStatefulWidget {
  const _StockCard({required this.meta, required this.onSaved});
  final J meta;
  final VoidCallback onSaved;
  @override
  ConsumerState<_StockCard> createState() => _StockCardState();
}

class _StockCardState extends ConsumerState<_StockCard> {
  late bool on = widget.meta.b('stock_enabled');
  late Map<String, String> ea = {for (final x in widget.meta.list('stock')) x.s('item'): x.has('ea') ? x.s('ea') : ''};
  Map<String, String> errors = const {};
  bool busy = false;

  Future<void> _save() async {
    final m = ScaffoldMessenger.of(context);
    setState(() {
      busy = true;
      errors = const {};
    });
    try {
      final j = await ref.read(adminRepositoryProvider).setStock(enabled: on, stock: [for (final x in widget.meta.list('stock')) (item: x.s('item'), ea: (ea[x.s('item')] ?? '').trim())]);
      m.showSnackBar(SnackBar(content: Text(j.b('stock_enabled') ? 'Stock saved' : 'Stock switched off — no stock limits are applied')));
      if (mounted) setState(() => busy = false);
      widget.onSaved();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          errors = e.fields;
        });
      }
      if (e.fields.isEmpty) m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.meta.list('stock');
    final last = st.where((x) => x.has('at')).firstOrNull;
    return SectionCard(
      key: const Key('stock-card'),
      title: 'Available quantity (stock)',
      children: [
        CheckboxListTile(
          key: const Key('stock-on'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: on,
          onChanged: (v) => setState(() => on = v ?? false),
          title: const Text('Use stock quantity', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        const Hint(
          'Tick this to keep a stock quantity. When it is not ticked there is no stock concept at all: no available quantity is shown on the New Order page, orders are never '
          'limited and nothing is deducted. When it is ticked, the quantity (EA) of each product still available is shown on the New Order page (Rohan Energy and HPCL) and an order '
          'cannot ask for more than this. It reduces by itself when an order is approved (not when it is submitted, so pending and rejected orders do not use it). An order cannot be '
          'approved if the available quantity does not cover it. When new stock arrives, type the new available total and save. Leave a product blank for no limit.',
        ),
        if (on) ...[
          for (final x in st)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SyncField(
                    key: Key('stock-${x.s('item')}'),
                    label: '${x.s('item')} (EA)',
                    hint: 'No limit',
                    value: ea[x.s('item')] ?? '',
                    digits: true,
                    dense: false,
                    error: errors['stock_${x.s('pid')}'],
                    onChanged: (v) => ea[x.s('item')] = v,
                  ),
                  if (x.has('total') && x.i('used') > 0) Hint('${fmtN(x.i('total'))} EA set${x.has('at') ? ' on ${fmtDateTime(x.s('at'))}' : ''} − ${fmtN(x.i('used'))} EA approved since'),
                ],
              ),
            ),
          Hint(last != null ? 'Last changed by ${last.s('by').isEmpty ? 'admin' : last.s('by')} on ${fmtDateTime(last.s('at'))}' : 'Not set yet - no limit.'),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(key: const Key('stock-save'), onPressed: busy ? null : _save, child: const Text('Save')),
        ),
      ],
    );
  }
}

class _SkuCard extends ConsumerStatefulWidget {
  const _SkuCard({required this.meta, required this.onSaved});
  final J meta;
  final VoidCallback onSaved;
  @override
  ConsumerState<_SkuCard> createState() => _SkuCardState();
}

class _SkuCardState extends ConsumerState<_SkuCard> {
  late String brand = widget.meta.obj('brands').m.keys.firstOrNull ?? '';
  String name = '';
  String? err;
  bool busy = false;
  int _gen = 0;

  Future<void> _add() async {
    final m = ScaffoldMessenger.of(context);
    if (name.trim().isEmpty) {
      setState(() => err = 'Enter the SKU name.');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    try {
      await ref.read(adminRepositoryProvider).addProduct(name.trim(), brand);
      m.showSnackBar(const SnackBar(content: Text('SKU added')));
      if (mounted) {
        setState(() {
          busy = false;
          name = '';
          _gen++;
        });
      }
      widget.onSaved();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          err = e.message;
        });
      }
    }
  }

  Future<void> _delete(J p) async {
    final m = ScaffoldMessenger.of(context);
    if (!await confirmDialog(
      context,
      'Delete SKU',
      '“${p.s('name')}” will be removed along with its price, GST %, available quantity and FOC rules. Orders that already contain it are not changed.',
      'Delete',
      danger: true,
    )) {
      return;
    }
    try {
      await ref.read(adminRepositoryProvider).deleteProduct(p.i('pid'));
      m.showSnackBar(const SnackBar(content: Text('SKU deleted')));
      widget.onSaved();
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final brands = widget.meta.obj('brands');
    final prods = widget.meta.list('products');
    return SectionCard(
      key: const Key('sku-card'),
      title: 'Brands & SKUs',
      sub:
          'Every product Rohan Energy officers can order is a SKU under one of the two brands. After adding a SKU, a Rohan Energy officer must set its price and GST % (Set prices) before '
          'an order containing it can be submitted. Deleting a SKU removes its price, GST %, available quantity and FOC rules; orders that already contain it are not changed.',
      children: [
        for (final b in brands.m.keys) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(brands.obj(b).s('name'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Hint(
            brands.obj(b).b('same_party')
                ? 'Dispatch to and Invoice to are always the same (sold straight to the outlet)'
                : 'Dispatch to and Invoice to are different (billed through the HPCL office)',
          ),
          for (final p in prods.where((p) => p.s('brand') == b))
            ListTile(
              key: Key('sku-${p.s('name')}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(p.s('name')),
              trailing: TextButton(
                key: Key('sku-delete-${p.s('name')}'),
                style: TextButton.styleFrom(foregroundColor: kRed),
                onPressed: () => _delete(p),
                child: const Text('Delete'),
              ),
            ),
          if (!prods.any((p) => p.s('brand') == b)) const Hint('No SKU yet'),
        ],
        const Divider(height: 24),
        DropdownButtonFormField<String>(
          key: const Key('sku-brand'),
          initialValue: brand,
          decoration: const InputDecoration(labelText: 'Brand', border: OutlineInputBorder(), isDense: true),
          items: [for (final b in brands.m.keys) DropdownMenuItem(value: b, child: Text(brands.obj(b).s('name')))],
          onChanged: (v) => setState(() => brand = v ?? brand),
        ),
        const SizedBox(height: 8),
        SyncField(key: Key('sku-name-$_gen'), label: 'New SKU name', hint: 'e.g. HP DEF - 1X10L', value: name, dense: false, error: err, onChanged: (v) => name = v),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(key: const Key('sku-add'), onPressed: busy ? null : _add, child: const Text('+ Add SKU')),
        ),
      ],
    );
  }
}
