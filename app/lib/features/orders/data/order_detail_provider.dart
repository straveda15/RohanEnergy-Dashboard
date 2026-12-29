import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'order_models.dart';
import 'orders_repository.dart';

/// The order shown on the order page.
class OrderDetail extends AsyncNotifier<Order> {
  OrderDetail(this.id);
  final int id;

  @override
  Future<Order> build() => ref.watch(ordersRepositoryProvider).get(id, figures: true);

  /// Shows the order the server sent back from an action at once, without waiting for the next reload
  /// (on a slow connection the old buttons stayed on screen). Such an answer carries no line figures: the shown ones are kept.
  void show(Order o) {
    if (!ref.mounted || o.id != id || o.events.isEmpty) return;
    state = AsyncData(o.figures == null ? o.copyWith(figures: state.value?.figures) : o);
  }
}

final orderDetailProvider = AsyncNotifierProvider.autoDispose.family<OrderDetail, Order, int>(OrderDetail.new);
