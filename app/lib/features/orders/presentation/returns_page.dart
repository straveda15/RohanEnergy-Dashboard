import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/ui.dart';

import '../../../core/util/format.dart';
import '../../../core/widgets/common.dart';
import '../application/order_list_controller.dart';
import '../data/order_models.dart';
import '../data/orders_repository.dart';
import '../../shell/live_updates.dart';
import 'order_labels.dart';

final returnsProvider = FutureProvider.autoDispose.family<List<OrderReturn>, (String, String)>(
    (ref, f) => ref.watch(ordersRepositoryProvider).returns(status: f.$1, q: f.$2));

const _retLabel = {'pending': 'Return requested', 'approved': 'Returned', 'rejected': 'Return rejected'};

Pill returnPill(String status) => switch (status) {
      'pending' => Pill(_retLabel[status]!, color: const Color(0xFF92400E), bg: const Color(0xFFFEF3C7)),
      'approved' => Pill(_retLabel[status]!, color: const Color(0xFF5521B5), bg: const Color(0xFFEDEBFE)),
      _ => Pill(_retLabel[status] ?? status, color: const Color(0xFF9B1C1C), bg: const Color(0xFFFDE8E8)),
    };

/// The Returns page: return requests of the orders this user sees (pending first); approve / reject the ones the server says this user decides.
class ReturnsPage extends ConsumerStatefulWidget {
  const ReturnsPage({super.key});

  @override
  ConsumerState<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends ConsumerState<ReturnsPage> {
  String _status = '', _q = '';
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _decide(OrderReturn r, bool approve) async {
    final c = TextEditingController();
    String? err;
    final comment = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('${approve ? 'Approve' : 'Reject'} return of ${r.ref}'),
          content: TextField(
            key: const Key('ret-comment'),
            controller: c,
            maxLength: 500,
            decoration: InputDecoration(labelText: approve ? 'Comment (optional)' : 'Reason (required)', errorText: err, border: const OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              key: const Key('ret-ok'),
              onPressed: () {
                if (!approve && c.text.trim().isEmpty) return set(() => err = 'Please enter a reason for rejecting this return.');
                Navigator.pop(ctx, c.text.trim());
              },
              child: Text(approve ? 'Approve' : 'Reject'),
            ),
          ],
        ),
      ),
    );
    if (comment == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      await ref.read(ordersRepositoryProvider).decideReturn(r.id, approve: approve, comment: comment);
      m.showSnackBar(SnackBar(content: Text('Return of ${r.ref} ${approve ? 'approved' : 'rejected'}')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    }
    ref.invalidate(returnsProvider);
    ref.invalidate(ordersMetaProvider);
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(returnsProvider((_status, _q)));
    ref.listen(pollTickProvider, (_, _) {
      if (ModalRoute.of(context)?.isCurrent ?? true) ref.invalidate(returnsProvider((_status, _q)));
    });
    return Column(children: [
      FilterPanel(margin: const EdgeInsets.fromLTRB(12, 10, 12, 2), children: [
        TextField(
          key: const Key('returns-search'),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Order no., outlet, SAP code or credit note', contentPadding: EdgeInsets.symmetric(vertical: 10)),
          onChanged: (v) {
            _t?.cancel();
            _t = Timer(const Duration(milliseconds: 400), () => setState(() => _q = v.trim()));
          },
        ),
        const SizedBox(height: 8),
        ChipWrap(children: [
          for (final st in ['', 'pending', 'approved', 'rejected'])
            FilterChip(
                visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, showCheckmark: false,
                label: Text(st.isEmpty ? 'All' : _retLabel[st]!), selected: _status == st, onSelected: (_) => setState(() => _status = st)),
        ]),
      ]),
      Expanded(
        child: a.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(message: ErrorView.messageOf(e), onRetry: () => ref.invalidate(returnsProvider)),
          data: (rows) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(returnsProvider),
            child: rows.isEmpty
                ? ListView(children: const [SizedBox(height: 300, child: EmptyView(message: 'No return requests.'))])
                : ListView.builder(
                    key: const Key('returns-list'),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: rows.length,
                    itemBuilder: (_, i) => _ReturnCard(rows[i], onDecide: _decide),
                  ),
          ),
        ),
      ),
    ]);
  }
}

class _ReturnCard extends StatelessWidget {
  const _ReturnCard(this.r, {required this.onDecide});
  final OrderReturn r;
  final Future<void> Function(OrderReturn, bool) onDecide;

  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13);
    return Card(
      key: Key('return-${r.ref}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => context.push('/order/${r.orderId}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(r.ref ?? '', style: const TextStyle(fontWeight: FontWeight.w700))), returnPill(r.status)]),
            Text(r.outlet ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('SAP ${r.roCode ?? ''} · ${fmtN(r.totalEa)} EA · ${fmtN(r.totalVol)} L', style: sub),
            const SizedBox(height: 6),
            Text('Reason: ${r.reason}'),
            Text('Credit note: ${r.creditNote}'),
            Text('Requested by ${r.requestedByName}${r.requestedAt != null ? ' · ${r.requestedAt}' : ''}', style: sub),
            if (r.decidedByName != null)
              Text('${r.status == 'approved' ? 'Approved' : 'Rejected'} by ${r.decidedByName}${(r.decisionComment ?? '').isNotEmpty ? ': “${r.decisionComment}”' : ''}', style: sub),
            if (r.canDecide)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(child: OutlinedButton(key: Key('ret-reject-${r.ref}'), onPressed: () => onDecide(r, false), child: const Text('Reject'))),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(key: Key('ret-approve-${r.ref}'), onPressed: () => onDecide(r, true), child: const Text('Approve'))),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
