import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../sap/sap_data.dart';

/// orders.js CHG_TTL / CHG_ACT
const changeLogTitles = {'sap': 'SAP Numbers', 'mis': 'MIS', 'foc': 'FOC'};
const _actions = {'added': 'Added', 'edited': 'Edited', 'deleted': 'Deleted', 'import': 'Excel upload'};

/// "Who changed what" of one page (orders.php change_log): newest first, a search, 50 at a time with "Show older changes".
class ChangeLogScreen extends ConsumerStatefulWidget {
  const ChangeLogScreen({super.key, required this.area});
  final String area;

  @override
  ConsumerState<ChangeLogScreen> createState() => _ChangeLogScreenState();
}

class _ChangeLogScreenState extends ConsumerState<ChangeLogScreen> {
  final _rows = <J>[];
  int _page = 0, _pages = 1, _total = 0, _seq = 0;
  String _q = '';
  bool _loading = true;
  Object? _error;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final seq = ++_seq;
    setState(() => (_loading = true, _error = null));
    try {
      final j = await ref.read(sapRepositoryProvider).changeLog(widget.area, page: reset ? 1 : _page + 1, q: _q);
      if (!mounted || seq != _seq) return;
      setState(() {
        if (reset) _rows.clear();
        _rows.addAll(j.list('rows'));
        _page = j.i('page');
        _pages = j.i('pages');
        _total = j.i('total');
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => (_loading = false, _error = e));
    }
  }

  String _v(Object? v) {
    if (v == null || '$v'.isEmpty) return '(blank)';
    final t = '$v';
    return t.length > 140 ? '${t.substring(0, 140)}…' : t;
  }

  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    return Scaffold(
      appBar: AppBar(title: Text('Change log · ${changeLogTitles[widget.area] ?? widget.area}')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            key: const Key('chg-search'),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search a name, SAP code, outlet, field…', border: OutlineInputBorder(), isDense: true),
            onChanged: (v) {
              _q = v.trim();
              _t?.cancel();
              _t = Timer(const Duration(milliseconds: 300), () => _load(reset: true));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Align(alignment: Alignment.centerLeft, child: Text('Every change made on this page: who changed it, what it was and what it became.', style: sub)),
        ),
        Expanded(
          child: _error != null && _rows.isEmpty
              ? ErrorView(message: 'Could not load the log: ${ErrorView.messageOf(_error!)}', onRetry: () => _load(reset: true))
              : _rows.isEmpty
                  ? (_loading ? const LoadingView() : EmptyView(message: _q.isNotEmpty ? 'Nothing found for this search.' : 'No changes have been recorded on this page yet.'))
                  : ListView.separated(
                      key: const Key('chg-list'),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                      itemCount: _rows.length + 1,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) {
                        if (i == _rows.length) {
                          return Column(children: [
                            Text('${fmtN(_total)} change${_total == 1 ? '' : 's'}${_q.isNotEmpty ? ' found' : ''}', key: const Key('chg-count'), style: sub),
                            if (_page < _pages)
                              TextButton(key: const Key('chg-more'), onPressed: _loading ? null : () => _load(reset: false), child: Text(_loading ? 'Loading…' : 'Show older changes')),
                          ]);
                        }
                        final r = _rows[i];
                        final deleted = r.s('action') == 'deleted';
                        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(6)),
                              child: Text(_actions[r.s('action')] ?? r.s('action'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(r.s('target').isEmpty ? r.s('summary') : r.s('target'), style: const TextStyle(fontWeight: FontWeight.w700))),
                          ]),
                          Text('${fmtDate(r.s('at'))} ${r.s('at').length >= 16 ? r.s('at').substring(11, 16) : ''}', style: sub),
                          Text('${r.s('summary')} · by ${r.s('by').isEmpty ? '—' : r.s('by')}${r.s('role').isNotEmpty ? ' (${r.s('role')})' : ''}', style: sub),
                          for (final c in (r['changes'] as List? ?? const []))
                            Text.rich(TextSpan(children: [
                              TextSpan(text: '${(c as List)[0]}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                              if (deleted)
                                TextSpan(text: _v(c.length > 1 ? c[1] : null))
                              else ...[
                                if (c.length > 1 && c[1] != null && '${c[1]}'.isNotEmpty) TextSpan(text: '${_v(c[1])} → ', style: const TextStyle(color: Color(0xFF9B1C1C))),
                                TextSpan(text: _v(c.length > 2 ? c[2] : null), style: const TextStyle(color: Color(0xFF046C4E))),
                              ],
                            ]), style: const TextStyle(fontSize: 13)),
                          for (final l in r.strings('lines')) Text('• $l', style: const TextStyle(fontSize: 13)),
                          if (r.s('note').isNotEmpty) Text(r.s('note'), style: sub),
                        ]);
                      },
                    ),
        ),
      ]),
    );
  }
}
