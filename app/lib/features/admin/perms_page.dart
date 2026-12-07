import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

final permsProvider = FutureProvider.autoDispose<J>((ref) async => (await ref.watch(adminRepositoryProvider).meta()).obj('perms'));

/// orders.js PERM_DEFS: the switches, with what each one does when ticked and when not (the web's words).
const permDefs = [
  (
    'hpcl_edit_rates',
    'Allow HPCL officers to edit product rates',
    'HPCL officers get the “₹ Set prices & GST %” button and can change the price and GST % of every product.',
    'Only Rohan Energy officers set the product prices and GST %. HPCL officers see the rates but cannot change them.',
  ),
  (
    'auto_invoice',
    'Auto-generate the Tax Invoice',
    'Approving an order (placed by HPCL or by Rohan Energy) generates the Sales Order and the Tax Invoice (with its number and QR code).',
    'Approving generates only the Sales Order. The Tax Invoice is then uploaded from the order page (PDF, Word, Excel, CSV or image) — by you or by a Rohan Energy officer, for orders placed by HPCL and by Rohan Energy alike. HPCL officers can view and download it. The choice is fixed on each order when it is approved.',
  ),
  (
    'hpcl_receipt',
    'Allow HPCL officers to upload the payment receipt',
    'Rohan Energy and HPCL officers can both upload the payment receipt.',
    'Only Rohan Energy officers can upload the payment receipt. HPCL officers can still view and download it.',
  ),
  (
    'payment_step',
    'Keep the “Confirm payment” step in the order flow',
    'After Transit, a Rohan Energy Super Admin, Zone Officer or Regional Officer must confirm the payment with the UTR / transaction id (or reject it with a reason). The Proof of Delivery can be uploaded only after it.',
    'The Confirm payment step is skipped: nobody is asked for a UTR and the Proof of Delivery can be uploaded as soon as the payment receipt is there. Payments already confirmed stay in the order history.',
  ),
  (
    'hpcl_tax_invoice',
    'Allow HPCL to see the Tax Invoice',
    'Everybody at HPCL who can see an order (officers, outlets, the HPCL Super Admin) sees its Tax Invoice (number, PDF / uploaded file, download) next to the Sales Order.',
    'The Tax Invoice is hidden from HPCL (officers, outlets and the HPCL Super Admin): they see the Sales Order only - no Tax Invoice button, number or file, in the order lists, the order page and the RO Report. Rohan Energy officers and the Rohan Energy Super Admin still see it.',
  ),
];
const retOrgs = [('rohan', 'Rohan Energy'), ('hpcl', 'HPCL')];
const retLevels = [('admin', 'Super Admin'), ('zone', 'Zone Officer'), ('regional', 'Regional Officer (RO)')];

/// orders.js drawPerms / savePerms (Rohan Energy Super Admin): what HPCL officers may do, how the Tax Invoice is made, and who decides returns.
class PermsPage extends ConsumerStatefulWidget {
  const PermsPage({super.key});
  @override
  ConsumerState<PermsPage> createState() => _PermsPageState();
}

class _PermsPageState extends ConsumerState<PermsPage> {
  Map<String, bool>? on;
  String? error;
  bool busy = false;

  List<String> get _keys => [
    for (final d in permDefs) d.$1,
    for (final o in retOrgs)
      for (final l in retLevels) 'ret_${o.$1}_${l.$1}',
  ];

  Future<void> _save() async {
    final m = ScaffoldMessenger.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(adminRepositoryProvider).setPerms({for (final k in _keys) k: on![k] ?? false});
      ref.invalidate(ordersMetaProvider);
      ref.invalidate(permsProvider);
      m.showSnackBar(const SnackBar(content: Text('Permissions saved')));
      if (mounted) {
        setState(() {
          busy = false;
          on = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(permsProvider);
    final p = a.value;
    if (p == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(permsProvider)) : const LoadingView();
    on ??= {for (final k in _keys) k: p.b(k)};
    final retOn = [
      for (final o in retOrgs)
        for (final l in retLevels)
          if (on!['ret_${o.$1}_${l.$1}'] == true) '${o.$2} ${l.$2}',
    ];
    return ListView(
      key: const Key('perms-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        SectionCard(
          title: 'Permissions',
          sub: 'Tick what you want to allow, then press Save. A change applies to everyone straight away. Orders that are already approved keep the way their Tax Invoice was made.',
          children: [
            for (final d in permDefs)
              CheckboxListTile(
                key: Key('perm-${d.$1}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: on![d.$1] ?? false,
                onChanged: (v) => setState(() => on![d.$1] = v ?? false),
                title: Text(d.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(on![d.$1] == true ? d.$3 : d.$4, key: Key('perm-hint-${d.$1}')),
              ),
          ],
        ),
        SectionCard(
          title: 'Return approval',
          sub:
              'Anybody who can see a completed order (Super Admin, Zone Officer, Regional Officer) can request its return with a reason and a credit note. Choose who may approve or '
              'reject a return — they decide the returns of their own zone / regions. Tick one or more:',
          children: [
            for (final o in retOrgs) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(o.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              for (final l in retLevels)
                CheckboxListTile(
                  key: Key('perm-ret_${o.$1}_${l.$1}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: on!['ret_${o.$1}_${l.$1}'] ?? false,
                  onChanged: (v) => setState(() => on!['ret_${o.$1}_${l.$1}'] = v ?? false),
                  title: Text(l.$2),
                ),
            ],
            Hint(retOn.isNotEmpty ? 'Returns are approved by: ${retOn.join(', ')}.' : '⚠ Nobody is ticked: returns can be requested but nobody can approve them.', key: const Key('perm-ret-sum')),
          ],
        ),
        if (error != null) Note(error!, color: kErr),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(key: const Key('perms-save'), onPressed: busy ? null : _save, child: const Text('Save permissions')),
        ),
        Hint(p.has('at') ? 'Last changed by ${p.s('by').isEmpty ? 'admin' : p.s('by')} on ${fmtDateTime(p.s('at'))}' : 'Not changed yet — these are the standard settings.'),
      ],
    );
  }
}
