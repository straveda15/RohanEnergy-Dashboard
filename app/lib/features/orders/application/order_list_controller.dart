import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/order_models.dart';
import '../data/orders_repository.dart';

/// The filters of a list, as the web's lists (status, search, month, date range, zone for the super admin).
class ListFilters {
  const ListFilters({this.status = '', this.q = '', this.month = '', this.from = '', this.to = '', this.zone = ''});
  final String status, q, month, from, to, zone;

  ListFilters copyWith({String? status, String? q, String? month, String? from, String? to, String? zone}) => ListFilters(
      status: status ?? this.status, q: q ?? this.q, month: month ?? this.month, from: from ?? this.from, to: to ?? this.to, zone: zone ?? this.zone);

  bool get any => status.isNotEmpty || q.isNotEmpty || month.isNotEmpty || from.isNotEmpty || to.isNotEmpty || zone.isNotEmpty;
}

class OrderListState {
  const OrderListState({this.filters = const ListFilters(), this.orders = const [], this.hasMore = false, this.loading = true, this.loadingMore = false, this.error});
  final ListFilters filters;
  final List<Order> orders;
  final bool hasMore, loading, loadingMore;
  final Object? error;

  OrderListState copyWith({ListFilters? filters, List<Order>? orders, bool? hasMore, bool? loading, bool? loadingMore, Object? error, bool clearError = false}) =>
      OrderListState(
        filters: filters ?? this.filters,
        orders: orders ?? this.orders,
        hasMore: hasMore ?? this.hasMore,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        error: clearError ? null : (error ?? this.error),
      );
}

/// One list per page id: myorders | approvals | allorders.
final orderListProvider = NotifierProvider.autoDispose.family<OrderListController, OrderListState, String>(OrderListController.new);

class OrderListController extends Notifier<OrderListState> {
  OrderListController(this.page);
  final String page;
  static const pageSize = 30;
  int _seq = 0;

  OrdersRepository get _repo => ref.read(ordersRepositoryProvider);

  @override
  OrderListState build() {
    Future.microtask(refresh);
    return const OrderListState();
  }

  /// The query the web sends for this page (orders.js listParams).
  Map<String, String> _query(ListFilters f) {
    if (page == 'approvals') return {'status': 'pending', 'awaiting': '1'};
    return {
      if (f.status.isNotEmpty) 'status': f.status,
      if (f.q.isNotEmpty) 'q': f.q,
      if (f.month.isNotEmpty) 'month': f.month,
      if (f.from.isNotEmpty) 'date_from': f.from,
      if (f.to.isNotEmpty) 'date_to': f.to,
      if (f.zone.isNotEmpty) 'zone': f.zone,
    };
  }

  Future<void> refresh() async {
    final seq = ++_seq;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final p = await _repo.list(_query(state.filters), limit: pageSize);
      if (seq != _seq) return;
      state = state.copyWith(orders: p.orders, hasMore: p.hasMore, loading: false);
    } catch (e) {
      if (seq != _seq) return;
      state = state.copyWith(loading: false, error: e);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final seq = _seq;
    state = state.copyWith(loadingMore: true);
    try {
      final p = await _repo.list(_query(state.filters), offset: state.orders.length, limit: pageSize);
      if (seq != _seq) return;
      state = state.copyWith(orders: [...state.orders, ...p.orders], hasMore: p.hasMore, loadingMore: false);
    } catch (e) {
      if (seq != _seq) return;
      state = state.copyWith(loadingMore: false, error: e);
    }
  }

  /// The web's quiet re-check (orders.js refreshList): the rows on screen are read again and replaced only when something changed; no spinner,
  /// the scroll position stays. Skipped while a page is loading, and for very long lists (over 200 rows loaded) that only a pull refreshes.
  Future<void> poll() async {
    if (state.loading || state.loadingMore || state.error != null || state.orders.length > 200) return;
    final seq = _seq;
    try {
      final p = await _repo.list(_query(state.filters), limit: state.orders.length < pageSize ? pageSize : state.orders.length);
      if (seq != _seq || state.loading || state.loadingMore) return;
      if (!listEquals(p.orders, state.orders) || p.hasMore != state.hasMore) state = state.copyWith(orders: p.orders, hasMore: p.hasMore);
    } catch (_) {}   // a missed check is fine: the next one tries again
  }

  void setFilters(ListFilters f) {
    state = state.copyWith(filters: f);
    refresh();
  }
}

/// orders.php meta, shared by the lists (zones, perms) and the bottom bar (orders waiting for this user).
final ordersMetaProvider = FutureProvider.autoDispose<OrdersMeta>((ref) => ref.watch(ordersRepositoryProvider).meta());

/// An order the user asked to edit from its page: the New Order form opens it.
final editRequestProvider = NotifierProvider<EditRequest, Order?>(EditRequest.new);

class EditRequest extends Notifier<Order?> {
  @override
  Order? build() => null;
  void open(Order o) => state = o;
  Order? take() {
    final o = state;
    state = null;
    return o;
  }
}
