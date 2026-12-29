import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common.dart';
import '../../sap/sap_data.dart' show roName;
import '../data/orders_repository.dart';

/// The web's "SAP numbers under you" below the New Order form: tick one to fill the outlet details above; untick it to clear them.
class SapPickList extends ConsumerStatefulWidget {
  const SapPickList({super.key, required this.selected, required this.onPick});
  final String selected;

  /// The ticked SAP code; '' when the tick is taken off.
  final ValueChanged<String> onPick;

  @override
  ConsumerState<SapPickList> createState() => _SapPickListState();
}

class _SapPickListState extends ConsumerState<SapPickList> with AutomaticKeepAliveClientMixin {
  Timer? _t;
  int _seq = 0;
  String _q = '';
  ({List<SapRow> rows, int page, int pages, int per, int total})? _data;
  String? _error;
  bool _busy = false;

  // the search and the page stay while the form above is scrolled to
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load(int page) async {
    final seq = ++_seq;
    setState(() => _busy = true);
    try {
      final d = await ref.read(ordersRepositoryProvider).sapPage(_q, page);
      if (!mounted || seq != _seq) return;
      setState(() => (_data = d, _error = null, _busy = false));
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => (_error = ErrorView.messageOf(e), _busy = false));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _data;
    const sub = TextStyle(fontSize: 12, color: AppColors.muted);
    return Card(
      key: const Key('sap-pick'),
      margin: const EdgeInsets.only(top: 20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('SAP numbers under you', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          const Text('Tick one to fill the outlet details above. Untick it to clear them.', style: sub),
          const SizedBox(height: 10),
          TextField(
            key: const Key('pick-search'),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search SAP code, outlet, district, sales area…', contentPadding: EdgeInsets.symmetric(vertical: 10)),
            onChanged: (v) {
              _q = v.trim();
              _t?.cancel();
              _t = Timer(const Duration(milliseconds: 300), () => _load(1));
            },
          ),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(children: [
                Text('Could not load the SAP numbers: $_error', style: const TextStyle(fontSize: 13, color: AppColors.red)),
                TextButton(onPressed: () => _load(d?.page ?? 1), child: const Text('Try again')),
              ]),
            )
          else if (d != null && d.rows.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Text(_q.isEmpty ? 'No SAP numbers have been given to you yet.' : 'No SAP number matches your search.', textAlign: TextAlign.center, style: sub))
          else if (d != null) ...[
            for (final r in d.rows)
              InkWell(
                key: Key('pick-${r.sapCode}'),
                onTap: () => widget.onPick(widget.selected == r.sapCode ? '' : r.sapCode),
                child: Container(
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 10, top: 2),
                      child: Icon(widget.selected == r.sapCode ? Icons.check_box : Icons.check_box_outline_blank, size: 22, color: widget.selected == r.sapCode ? AppColors.primary : AppColors.muted),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.outlet.isEmpty ? r.sapCode : r.outlet, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                        Text('${r.sapCode} · ${roName(r.ro)}', style: sub),
                        Text([r.district, r.salesArea].where((x) => x.isNotEmpty).join(' · '), style: sub),
                      ]),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Text('Showing ${fmtN((d.page - 1) * d.per + 1)}–${fmtN((d.page - 1) * d.per + d.rows.length)} of ${fmtN(d.total)}', style: sub),
              ),
              IconButton(key: const Key('pick-prev'), tooltip: 'Previous', onPressed: d.page > 1 && !_busy ? () => _load(d.page - 1) : null, icon: const Icon(Icons.chevron_left)),
              IconButton(key: const Key('pick-next'), tooltip: 'Next', onPressed: d.page < d.pages && !_busy ? () => _load(d.page + 1) : null, icon: const Icon(Icons.chevron_right)),
            ]),
          ],
        ]),
      ),
    );
  }
}
