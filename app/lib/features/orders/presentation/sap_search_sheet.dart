import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../data/orders_repository.dart';

/// Search the SAP numbers this user may order for (the server's SAP list); returns the picked SAP code.
Future<String?> showSapSearch(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: _SapSearch()),
    );

class _SapSearch extends ConsumerStatefulWidget {
  const _SapSearch();

  @override
  ConsumerState<_SapSearch> createState() => _SapSearchState();
}

class _SapSearchState extends ConsumerState<_SapSearch> {
  final _q = TextEditingController();
  Timer? _t;
  int _seq = 0;
  List<SapRow>? _rows;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final seq = ++_seq;
    setState(() => _busy = true);
    try {
      final rows = await ref.read(ordersRepositoryProvider).searchSap(_q.text.trim());
      if (!mounted || seq != _seq) return;
      setState(() {
        _rows = rows;
        _error = null;
        _busy = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = ErrorView.messageOf(e);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: TextField(
          key: const Key('sap-search'),
          controller: _q,
          autofocus: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'SAP code, outlet name, district…',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) {
            _t?.cancel();
            _t = Timer(const Duration(milliseconds: 300), _search);
          },
        ),
      ),
      if (_busy) const LinearProgressIndicator(),
      Expanded(
        child: _error != null
            ? ErrorView(message: _error!, onRetry: _search)
            : _rows == null
                ? const LoadingView()
                : _rows!.isEmpty
                    ? const EmptyView(message: 'No SAP number found.')
                    : ListView.separated(
                        itemCount: _rows!.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final r = _rows![i];
                          return ListTile(
                            key: Key('sap-row-${r.sapCode}'),
                            title: Text(r.outlet.isEmpty ? r.sapCode : r.outlet),
                            subtitle: Text([r.sapCode, r.district, r.ro].where((s) => s.isNotEmpty).join(' · ')),
                            onTap: () => Navigator.of(context).pop(r.sapCode),
                          );
                        },
                      ),
      ),
    ]);
  }
}
