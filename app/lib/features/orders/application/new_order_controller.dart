import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../data/order_models.dart';
import '../data/orders_repository.dart';
import 'order_list_controller.dart';

/// One line of the form: what the user picked and typed. Everything worked out (EA, FOC, litres, amount) comes from the server's quote.
class FormLine {
  const FormLine(this.key, this.item, this.qtyText, {this.focText, this.finalText, this.gstText, this.rateText});
  final int key; // stable id for the widget
  final String item;
  final String qtyText; // digits, in the product's unit (EA, or cartons for the 5 L)

  /// Typed on the line by a user who may change the rate / FOC while placing (null / empty = follows the FOC list / the price list).
  final String? focText, finalText, gstText;

  /// A saved draft's rate (before GST) when it is opened again; sent until the final rate is typed.
  final String? rateText;
  FormLine withQty(String q) => FormLine(key, item, q, focText: focText, finalText: finalText, gstText: gstText, rateText: rateText);
  FormLine withRf({String? foc, String? finalRate, String? gst, bool clearRate = false}) => FormLine(key, item, qtyText,
      focText: foc ?? focText, finalText: finalRate ?? finalText, gstText: gst ?? gstText, rateText: clearRate ? null : rateText);
}

class OrderFormState {
  const OrderFormState({
    this.meta,
    this.loadError,
    this.orderId = 0,
    this.ref,
    this.editStatus = 'draft',
    this.sapCode = '',
    this.date,
    this.remarks = '',
    this.lines = const [],
    this.quote,
    this.quoting = false,
    this.quoteError,
    this.fieldErrors = const {},
    this.showErrors = false,
    this.saving = false,
    this.message,
    this.uncertain = false,
    required this.clientRef,
  });

  final OrdersMeta? meta;
  final Object? loadError;
  final int orderId; // 0 = a new order
  final String? ref; // the order being edited
  final String editStatus; // its status: draft | rejected | pending (decides the buttons, as on the web)
  final String sapCode;
  final String? date; // only sent when the server allows choosing it (the Rohan super admin's own order)
  final String remarks;
  final List<FormLine> lines;
  final Quote? quote;
  final bool quoting;
  final String? quoteError;
  final Map<String, String> fieldErrors; // from the last save / submit attempt (keys as the server: sap_code, date, items, item_<line index>)
  final bool showErrors; // after a save attempt every problem is shown, not only those of filled-in boxes
  final bool saving;
  final String? message; // a problem with the last save, shown above the buttons
  final bool uncertain; // the last save may or may not have reached the server: pressing again is safe (same client_ref)
  final String clientRef;

  bool get isNew => orderId == 0;

  OrderFormState copyWith({
    OrdersMeta? meta,
    Object? loadError,
    int? orderId,
    String? ref,
    String? editStatus,
    String? sapCode,
    String? date,
    String? remarks,
    List<FormLine>? lines,
    Quote? quote,
    bool? quoting,
    String? quoteError,
    bool clearQuoteError = false,
    Map<String, String>? fieldErrors,
    bool? showErrors,
    bool? saving,
    String? message,
    bool clearMessage = false,
    bool? uncertain,
    String? clientRef,
  }) =>
      OrderFormState(
        meta: meta ?? this.meta,
        loadError: loadError ?? this.loadError,
        orderId: orderId ?? this.orderId,
        ref: ref ?? this.ref,
        editStatus: editStatus ?? this.editStatus,
        sapCode: sapCode ?? this.sapCode,
        date: date ?? this.date,
        remarks: remarks ?? this.remarks,
        lines: lines ?? this.lines,
        quote: quote ?? this.quote,
        quoting: quoting ?? this.quoting,
        quoteError: clearQuoteError ? null : (quoteError ?? this.quoteError),
        fieldErrors: fieldErrors ?? this.fieldErrors,
        showErrors: showErrors ?? this.showErrors,
        saving: saving ?? this.saving,
        message: clearMessage ? null : (message ?? this.message),
        uncertain: uncertain ?? this.uncertain,
        clientRef: clientRef ?? this.clientRef,
      );
}

/// The outcome of a save, for the screen to show.
class SaveDone {
  const SaveDone(this.order, this.submitted, {this.order2});
  final Order order;
  final bool submitted;
  final Order? order2; // a form with HP DEF and TATA goods is placed as two orders: this is the TATA one
}

/// "Order X submitted for approval" - or, for a form that was split by brand, both orders (the web's wording).
String submittedText(Order o, Order? o2) =>
    o2 != null ? 'Orders ${o.ref} (HP DEF) and ${o2.ref} (Tata Motors) submitted for approval' : 'Order ${o.ref} submitted for approval';

final newOrderProvider = NotifierProvider.autoDispose<NewOrderController, OrderFormState>(NewOrderController.new);

String newClientRef() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

class NewOrderController extends Notifier<OrderFormState> {
  OrdersRepository get _repo => ref.read(ordersRepositoryProvider);
  Timer? _timer;
  int _seq = 0;
  int _nextKey = 1;

  static const quoteDelay = Duration(milliseconds: 350);

  @override
  OrderFormState build() {
    ref.onDispose(() => _timer?.cancel());
    // an order opened for editing from its page while this form is open
    ref.listen(editRequestProvider, (_, o) {
      if (o != null && state.meta != null) openDraft(ref.read(editRequestProvider.notifier).take()!);
    });
    Future.microtask(load);
    return OrderFormState(clientRef: newClientRef());
  }

  Future<void> load() async {
    try {
      final meta = await _repo.meta();
      state = OrderFormState(meta: meta, clientRef: state.clientRef, sapCode: meta.me.sapCode);
      final asked = ref.read(editRequestProvider.notifier).take();   // "Edit" on an order's page
      if (asked != null) {
        await openDraft(asked);
      } else {
        await _runQuote();
      }
    } catch (e) {
      state = state.copyWith(loadError: e);
    }
  }

  /// Fresh prices / stock / minimums (after Set prices) without touching what is typed; the figures follow.
  Future<void> refreshMeta() async {
    try {
      final meta = await _repo.meta();
      state = state.copyWith(meta: meta);
      _schedule(immediately: true);
    } catch (_) {}
  }

  /// A blank form (after a save, or "New order" while editing a draft).
  Future<void> reset() async {
    _timer?.cancel();
    final meta = state.meta;
    state = OrderFormState(meta: meta, clientRef: newClientRef(), sapCode: meta?.me.sapCode ?? '');
    await _runQuote();
  }

  void setSap(String v) {
    state = state.copyWith(sapCode: v.replaceAll(RegExp(r'\D'), ''), fieldErrors: _without(state.fieldErrors, 'sap_code'));
    _schedule();
  }

  void setDate(String v) {
    state = state.copyWith(date: v, fieldErrors: _without(state.fieldErrors, 'date'));
    _schedule(immediately: true);
  }

  void setRemarks(String v) => state = state.copyWith(remarks: v);

  void addItem(String item) {
    if (state.lines.any((l) => l.item == item)) return;
    state = state.copyWith(lines: [...state.lines, FormLine(_nextKey++, item, '')], fieldErrors: _without(state.fieldErrors, 'items'));
    _schedule(immediately: true);
  }

  void setQty(int key, String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(lines: [for (final l in state.lines) l.key == key ? l.withQty(digits) : l], fieldErrors: const {});
    _schedule();
  }

  void setFoc(int key, String v) => _setRf(key, foc: v.replaceAll(RegExp(r'\D'), ''));
  void setFinal(int key, String v) => _setRf(key, finalRate: v.replaceAll(RegExp(r'[^0-9.]'), ''), clearRate: true);
  void setGst(int key, String v) => _setRf(key, gst: v.replaceAll(RegExp(r'[^0-9.]'), ''));

  void _setRf(int key, {String? foc, String? finalRate, String? gst, bool clearRate = false}) {
    state = state.copyWith(lines: [for (final l in state.lines) l.key == key ? l.withRf(foc: foc, finalRate: finalRate, gst: gst, clearRate: clearRate) : l], fieldErrors: const {});
    _schedule();
  }

  void removeLine(int key) {
    state = state.copyWith(lines: state.lines.where((l) => l.key != key).toList(), fieldErrors: const {});
    _schedule(immediately: true);
  }

  /// Opens one of the user's drafts in the form.
  Future<void> openDraft(Order o) async {
    _timer?.cancel();
    // a draft saved with its own FOC / rate: opened with them again (the server shows them as saved)
    final rf = state.meta?.rateFoc ?? false;
    final lines = [
      for (final i in o.items)
        FormLine(_nextKey++, i.item, '',
            focText: rf && i.paid != null && i.foc > 0 ? '${i.foc}' : null,
            rateText: rf && i.rate != null ? '${i.rate}' : null,
            gstText: rf && i.rate != null && i.gst != null ? '${i.gst}' : null)
    ];
    state = OrderFormState(
      meta: state.meta, clientRef: newClientRef(), orderId: o.id, ref: o.ref, editStatus: o.status, sapCode: o.sapCode ?? '', remarks: o.remarks ?? '', lines: lines);
    // the server turns the saved EA back into the unit typed (cartons for the 5 L)
    final q = await _runQuote(items: [
      for (var k = 0; k < o.items.length; k++)
        {
          'item': o.items[k].item,
          'ea': o.items[k].paid ?? o.items[k].ea,
          if ((lines[k].focText ?? '').isNotEmpty) 'foc': lines[k].focText,
          if ((lines[k].rateText ?? '').isNotEmpty) 'rate': lines[k].rateText,
          if ((lines[k].gstText ?? '').isNotEmpty) 'gst': lines[k].gstText,
        }
    ]);
    if (q != null && q.lines.length == lines.length) {
      state = state.copyWith(lines: [for (var k = 0; k < lines.length; k++) lines[k].withQty(q.lines[k].qty?.toString() ?? '')]);
    }
  }

  void _schedule({bool immediately = false}) {
    _timer?.cancel();
    state = state.copyWith(quoting: true);
    _timer = Timer(immediately ? Duration.zero : quoteDelay, _runQuote);
  }

  List<Map<String, Object?>> _items() => [
        for (final l in state.lines)
          {
            'item': l.item,
            'qty': int.tryParse(l.qtyText),
            if ((l.focText ?? '').isNotEmpty) 'foc': l.focText,
            if ((l.finalText ?? '').isNotEmpty) 'final': l.finalText,
            if ((l.finalText ?? '').isEmpty && (l.rateText ?? '').isNotEmpty) 'rate': l.rateText,
            if ((l.gstText ?? '').isNotEmpty) 'gst': l.gstText,
          }
      ];

  /// Asks the server; a slower answer to an older form is dropped.
  Future<Quote?> _runQuote({List<Map<String, Object?>>? items}) async {
    _timer?.cancel();
    final seq = ++_seq;
    state = state.copyWith(quoting: true);
    try {
      final q = await _repo.quote(id: state.orderId, date: state.date, sapCode: state.sapCode, items: items ?? _items());
      if (seq != _seq) return null;
      state = state.copyWith(quote: q, quoting: false, clearQuoteError: true);
      return q;
    } catch (e) {
      if (seq != _seq) return null;
      state = state.copyWith(quoting: false, quoteError: e is ApiException ? e.message : '$e');
      return null;
    }
  }

  /// First step of Save / Submit: a fresh quote, and the problems that stop it. Returns the quote to confirm, or null (problems shown).
  Future<Quote?> prepare({required bool submit}) async {
    if (state.saving) return null;
    state = state.copyWith(clearMessage: true);
    final q = await _runQuote();
    if (q == null) {
      state = state.copyWith(showErrors: true, message: state.quoteError ?? 'Could not check the order. Please try again.');
      return null;
    }
    final errs = <String, String>{};
    if (submit) {
      errs.addAll(q.submitErrors);
    } else {
      if (q.dateError != null) errs['date'] = q.dateError!;
      if (state.sapCode.isEmpty) {
        errs['sap_code'] = 'Enter the SAP code.';
      } else if (q.outlet == null) {
        errs['sap_code'] = q.sapError ?? 'Enter a valid SAP code.';
      }
      // a draft may leave blank lines out; filled-in ones must be valid
      for (var k = 0; k < state.lines.length && k < q.lines.length; k++) {
        if (state.lines[k].qtyText.isNotEmpty && q.lines[k].error != null) errs['items'] = 'Fix the highlighted items.';
      }
    }
    final lineProblem = submit && q.lines.any((l) => l.error != null);
    if (errs.isNotEmpty || lineProblem) {
      state = state.copyWith(fieldErrors: errs, showErrors: true, message: 'Please fix the highlighted fields.');
      return null;
    }
    return q;
  }

  /// Second step: saves exactly what [q] worked out. Safe to call again after a network problem (the same client_ref is sent).
  Future<SaveDone?> commit({required bool submit, required Quote q}) async {
    if (state.saving) return null;
    // the lines sent: all of them for a submission, the filled-in ones for a draft; EA = the server's "paid"
    final sent = <int>[for (var k = 0; k < state.lines.length; k++) if (submit || state.lines[k].qtyText.isNotEmpty) k];
    // the server's own Save payload for typed FOC / rate / GST % comes with each line (nothing is worked out here)
    final items = [for (final k in sent) {'item': q.lines[k].item, 'ea': q.lines[k].paid, ...q.lines[k].save}];
    state = state.copyWith(saving: true, clearMessage: true);
    try {
      final r = await _repo.save(
        id: state.orderId,
        date: q.dateEditable ? state.date : null,
        sapCode: state.sapCode,
        remarks: state.remarks.trim(),
        items: items,
        submit: submit,
        clientRef: state.clientRef,
      );
      state = state.copyWith(saving: false, uncertain: false);
      return SaveDone(r.order, r.submitted, order2: r.order2);
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.network || e.kind == ApiErrorKind.timeout) {
        state = state.copyWith(
          saving: false,
          uncertain: true,
          message: 'We could not confirm that the order was saved (${e.message}) Press the button again: the order will not be saved twice.',
        );
        return null;
      }
      if (e.status == 409 && !state.isNew && submit) {
        // a submission that reached the server before the connection dropped: the order is no longer a draft
        try {
          final o = await _repo.get(state.orderId);
          if (o.status == 'pending') {
            state = state.copyWith(saving: false);
            return SaveDone(o, true);
          }
        } catch (_) {}
      }
      // field errors refer to the lines that were sent: map them back to the form's lines
      final fe = <String, String>{};
      e.fields.forEach((k, v) {
        final m = RegExp(r'^(item|foc|rate|gst)_(\d+)$').firstMatch(k);
        if (m != null) {
          final idx = int.parse(m.group(2)!);
          if (idx < sent.length) fe['item_${sent[idx]}'] = v;
        } else {
          fe[k] = v;
        }
      });
      state = state.copyWith(saving: false, fieldErrors: fe, showErrors: true, message: e.message);
      return null;
    }
  }

  static Map<String, String> _without(Map<String, String> m, String k) => {...m}..remove(k);
}

/// The user's own drafts (only those can be edited), newest first.
final myDraftsProvider = FutureProvider.autoDispose.family<List<Order>, String>((ref, username) async {
  final all = await ref.watch(ordersRepositoryProvider).drafts();
  return all.where((o) => o.createdBy == username).toList();
});
