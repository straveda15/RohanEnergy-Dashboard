import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import 'admin_data.dart';

/// One line of the Edit order & rates form: the texts of its boxes, as typed or as the server filled them in.
class CLine {
  CLine({required this.key, required this.item, this.qty = '', this.foc, this.manual = false, this.rate, this.gst, this.fin, this.gst0, this.sync});
  final int key;
  final String item;
  String qty;
  String? foc; // typed FOC (manual); null = it follows the FOC list
  bool manual;
  String? rate, gst, fin; // null = the server fills it in (a new line: the list price; the final rate: from the rate)
  String? gst0; // the GST % as the rows were last drawn (the web's FOC note uses it)
  String? sync; // the box typed in last: rate | gst | final | blur
  int rev = 0; // bumps on every change, so an answer to an older version of the line is not taken over
  Map<String, Object?> toJson() => {'item': item, 'qty': qty, 'foc': manual ? (foc ?? '') : null, 'rate': rate, 'gst': gst, 'final': fin, 'sync': sync, 'gst0': gst0};
}

class CorrectState {
  const CorrectState({
    this.q,
    this.loadError,
    this.lines = const [],
    this.sap = '',
    this.remarks = '',
    this.quoting = false,
    this.saving = false,
    this.showErrors = false,
    this.saveErrors = const {},
    this.message,
  });
  final J? q; // the server's last answer
  final Object? loadError;
  final List<CLine> lines;
  final String sap, remarks;
  final bool quoting, saving, showErrors;
  final Map<String, String> saveErrors; // from a refused save (keys as the server: sap_code, items, item_<i>, foc_<i>, rate_<i>, gst_<i>)
  final String? message;

  /// The line of the server's answer for line [k] (null while the answer is for an older form)
  J? line(int k) {
    final ls = q?.list('lines') ?? const <J>[];
    return k < ls.length && ls[k].s('item') == lines[k].item ? ls[k] : null;
  }

  Map<String, String> get errors => showErrors ? {...(q?.obj('errors').m.map((k, v) => MapEntry(k, '$v')) ?? const {}), ...saveErrors} : saveErrors;
  bool get rates => q?.b('rates') ?? false;

  CorrectState copyWith({
    J? q,
    Object? loadError,
    List<CLine>? lines,
    String? sap,
    String? remarks,
    bool? quoting,
    bool? saving,
    bool? showErrors,
    Map<String, String>? saveErrors,
    String? message,
    bool clearMessage = false,
  }) => CorrectState(
    q: q ?? this.q,
    loadError: loadError ?? this.loadError,
    lines: lines ?? this.lines,
    sap: sap ?? this.sap,
    remarks: remarks ?? this.remarks,
    quoting: quoting ?? this.quoting,
    saving: saving ?? this.saving,
    showErrors: showErrors ?? this.showErrors,
    saveErrors: saveErrors ?? this.saveErrors,
    message: clearMessage ? null : (message ?? this.message),
  );
}

final correctOrderProvider = NotifierProvider.autoDispose.family<CorrectOrderController, CorrectState, int>(CorrectOrderController.new);

/// orders.js renderForm in the Super Admin's edit mode (a FOC column; for an order HPCL placed also rate / final rate / GST %): every figure, every
/// rate worked out from another and every check comes from the server (orders.php quote), the app only keeps the texts.
class CorrectOrderController extends Notifier<CorrectState> {
  CorrectOrderController(this.id);
  final int id;
  AdminRepository get _repo => ref.read(adminRepositoryProvider);
  Timer? _timer;
  int _seq = 0, _nextKey = 1;
  static const delay = Duration(milliseconds: 350);

  @override
  CorrectState build() {
    ref.onDispose(() => _timer?.cancel());
    Future.microtask(load);
    return const CorrectState();
  }

  Future<void> load() async {
    try {
      final q = await _repo.correctQuote(id, open: true);
      final lines = [
        for (final l in q.list('lines'))
          CLine(
            key: _nextKey++,
            item: l.s('item'),
            qty: l.s('qty'),
            foc: l.b('manual') ? l.s('foc') : null,
            manual: l.b('manual'),
            rate: l.s('rate'),
            gst: l.s('gst'),
            fin: l.s('final'),
            gst0: l.s('gst'),
          ),
      ];
      state = CorrectState(q: q, lines: lines, sap: q.s('sap_code'), remarks: q.obj('order').s('remarks'));
    } catch (e) {
      state = state.copyWith(loadError: e);
    }
  }

  CLine? _line(int key) => state.lines.where((l) => l.key == key).firstOrNull;
  void _changed({bool now = false}) {
    for (final l in state.lines) {
      l.rev++;
    }
    state = state.copyWith(lines: [...state.lines], saveErrors: const {}, quoting: true, clearMessage: true);
    _timer?.cancel();
    _timer = Timer(now ? Duration.zero : delay, _quote);
  }

  void setQty(int key, String v) {
    final l = _line(key);
    if (l == null) return;
    l.qty = v.replaceAll(RegExp(r'\D'), '');
    _changed();
  }

  void setFoc(int key, String v) {
    final l = _line(key);
    if (l == null) return;
    l.foc = v.replaceAll(RegExp(r'\D'), '');
    l.manual = true;
    _changed();
  }

  void setRate(int key, String v) {
    final l = _line(key);
    if (l == null) return;
    l.rate = v;
    l.sync = 'rate';
    _changed();
  }

  void setFinal(int key, String v) {
    final l = _line(key);
    if (l == null) return;
    l.fin = v;
    l.sync = 'final';
    _changed();
  }

  void setGst(int key, String v) {
    final l = _line(key);
    if (l == null) return;
    l.gst = v;
    l.sync = 'gst';
    _changed();
  }

  /// leaving the final rate: it shows the final rate of the rate that will be saved
  void finalDone(int key) {
    final l = _line(key);
    if (l == null) return;
    l.sync = 'blur';
    _changed(now: true);
  }

  void setSap(String v) {
    state = state.copyWith(sap: v.replaceAll(RegExp(r'\D'), ''));
    _changed();
  }

  void setRemarks(String v) => state = state.copyWith(remarks: v);

  /// renderItemRows: every final rate is drawn again from its rate, the GST % noted
  void _redraw() {
    for (final l in state.lines) {
      l.fin = null;
      l.gst0 = l.gst;
      l.sync = null;
    }
  }

  void add(String item) {
    if (state.lines.any((l) => l.item == item)) return;
    _redraw();
    state = state.copyWith(
      lines: [
        ...state.lines,
        CLine(key: _nextKey++, item: item),
      ],
    );
    _changed(now: true);
  }

  void remove(int key) {
    _redraw();
    state = state.copyWith(lines: state.lines.where((l) => l.key != key).toList());
    _changed(now: true);
  }

  /// Asks the server; a slower answer to an older form is dropped. The boxes the server works out are taken from its answer.
  Future<J?> _quote() async {
    _timer?.cancel();
    final seq = ++_seq;
    final sent = [for (final l in state.lines) l.toJson()];
    final keys = [for (final l in state.lines) l.key];
    final revs = [for (final l in state.lines) l.rev];
    try {
      final q = await _repo.correctQuote(id, sapCode: state.sap, lines: sent);
      if (seq != _seq) return null;
      final ls = q.list('lines');
      for (var k = 0; k < keys.length && k < ls.length; k++) {
        final l = _line(keys[k]);
        if (l == null || l.rev != revs[k]) continue; // changed since: the next answer fills it in
        final s = ls[k];
        // only the boxes the server works out: the rate from the final rate, the final rate from the rate / GST %, a new line's list price
        if (l.sync == 'final' || l.rate == null) l.rate = s.s('rate');
        if (l.sync != 'final' || l.fin == null) l.fin = s.s('final');
        l.gst ??= s.s('gst');
        l.gst0 ??= s.s('gst');
        if (!l.manual) l.foc = null;
      }
      state = state.copyWith(q: q, lines: [...state.lines], quoting: false);
      return q;
    } on ApiException catch (e) {
      if (seq == _seq) state = state.copyWith(quoting: false, message: e.message);
      return null;
    }
  }

  /// Save changes: the form's checks (from a fresh answer), then the save itself. Returns the order's ref when saved.
  Future<String?> save() async {
    if (state.saving) return null;
    state = state.copyWith(saving: true, clearMessage: true, saveErrors: const {});
    final q = await _quote();
    if (q == null) {
      state = state.copyWith(saving: false, message: state.message ?? 'Could not check the order. Please try again.');
      return null;
    }
    if (!q.b('can_save')) {
      state = state.copyWith(saving: false, showErrors: true, message: 'Please fix the highlighted fields.');
      return null;
    }
    try {
      final o = q.obj('order');
      final saved = await _repo.saveCorrection(
        id,
        sapCode: state.sap,
        date: o.s('order_date').length >= 10 ? o.s('order_date').substring(0, 10) : o.s('order_date'),
        remarks: state.remarks.trim(),
        items: [for (final l in q.list('lines')) l['save']],
      );
      state = state.copyWith(saving: false);
      return saved.s('ref');
    } on ApiException catch (e) {
      state = state.copyWith(saving: false, showErrors: true, saveErrors: e.fields, message: e.message);
      return null;
    }
  }
}
