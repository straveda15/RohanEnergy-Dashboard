import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../sap/sap_data.dart';

/// orders.js CHG_TTL / CHG_ACT
const changeLogTitles = {'sap': 'SAP Numbers', 'mis': 'MIS', 'foc': 'FOC'};
const _actions = {'added': 'Added', 'edited': 'Edited', 'deleted': 'Deleted', 'import': 'Excel upload'};
const _actionColors = {'added': AppColors.green, 'edited': AppColors.primary, 'deleted': AppColors.red, 'import': Color(0xFF6D28D9)};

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

  /// One change, on its own card: what kind and when, what it was made to, who made it, then each field with its old and new value.
  Widget _entry(J r, TextStyle sub) {
    final action = r.s('action');
    final color = _actionColors[action] ?? AppColors.muted;
    final target = r.s('target').isEmpty ? r.s('summary') : r.s('target');
    final at = r.s('at');
    final changes = r['changes'] as List? ?? const [];
    Widget line(String field, InlineSpan value) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 104, child: Text(field, style: const TextStyle(fontSize: 12, height: 1.35, color: AppColors.muted))),
            const SizedBox(width: 8),
            Expanded(child: Text.rich(value, style: const TextStyle(fontSize: 13, height: 1.3, color: AppColors.text))),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(appRadius)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
            child: Text(_actions[action] ?? action, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text('${fmtDate(at)} ${at.length >= 16 ? at.substring(11, 16) : ''}', textAlign: TextAlign.right, style: sub)),
        ]),
        const SizedBox(height: 8),
        Text(target, style: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text('by ${r.s('by').isEmpty ? '—' : r.s('by')}${r.s('role').isNotEmpty ? ' (${r.s('role')})' : ''}', style: sub),
        if (r.s('summary').isNotEmpty && r.s('summary') != target) Text(r.s('summary'), style: sub),
        if (changes.isNotEmpty) ...[
          const Divider(height: 16),
          for (final c in changes.cast<List<dynamic>>())
            line(
              '${c[0]}',
              action == 'deleted'
                  ? TextSpan(text: _v(c.length > 1 ? c[1] : null))
                  : TextSpan(children: [
                      if (c.length > 1 && c[1] != null && '${c[1]}'.isNotEmpty)
                        TextSpan(text: '${_v(c[1])}\n', style: const TextStyle(color: Color(0xFF9B1C1C), decoration: TextDecoration.lineThrough)),
                      TextSpan(text: _v(c.length > 2 ? c[2] : null), style: const TextStyle(color: Color(0xFF046C4E), fontWeight: FontWeight.w600)),
                    ]),
            ),
        ],
        for (final l in r.strings('lines')) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $l', style: const TextStyle(fontSize: 13))),
        if (r.s('note').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.s('note'), style: sub)),
      ]),
    );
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
                  : ListView.builder(
                      key: const Key('chg-list'),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                      itemCount: _rows.length + 1,
                      itemBuilder: (_, i) {
                        if (i == _rows.length) {
                          return Column(children: [
                            Text('${fmtN(_total)} change${_total == 1 ? '' : 's'}${_q.isNotEmpty ? ' found' : ''}', key: const Key('chg-count'), style: sub),
                            if (_page < _pages)
                              TextButton(key: const Key('chg-more'), onPressed: _loading ? null : () => _load(reset: false), child: Text(_loading ? 'Loading…' : 'Show older changes')),
                          ]);
                        }
                        return _entry(_rows[i], sub);
                      },
                    ),
        ),
      ]),
    );
  }
}
