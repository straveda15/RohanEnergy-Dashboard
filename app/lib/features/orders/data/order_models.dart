import 'package:freezed_annotation/freezed_annotation.dart';

part 'order_models.freezed.dart';
part 'order_models.g.dart';

/// The parts of orders.php `meta` the New Order screen uses. Figures (FOC, totals, amounts) never come from here: they come from `quote`.
@freezed
abstract class OrdersMeta with _$OrdersMeta {
  const factory OrdersMeta({
    required MetaMe me,
    @Default(<ProductInfo>[]) List<ProductInfo> products,
    @Default(<PriceInfo>[]) List<PriceInfo> prices,
    @Default(<StockInfo>[]) List<StockInfo> stock,
    @Default(false) bool stockEnabled,
    @Default(<String, dynamic>{}) Map<String, dynamic> zones,
    @Default(MetaPerms()) MetaPerms perms,
    @Default(MetaCount()) MetaCount awaiting,
    /// orders per status among those this user sees; the web's My Orders badge is counts.pending
    @Default(MetaCounts()) MetaCounts counts,
    @Default(FileRule()) FileRule pod,
    @Default(FileRule()) FileRule receipt,
    @Default(MetaReturns()) MetaReturns ret,
    /// what the app offers on New Order, by the server's rules (the web's "Set prices" and "Bulk order" buttons)
    @Default(MetaAppCaps()) MetaAppCaps appCaps,
  }) = _OrdersMeta;

  factory OrdersMeta.fromJson(Map<String, dynamic> json) => _$OrdersMetaFromJson(json);
}

@freezed
abstract class MetaPerms with _$MetaPerms {
  const factory MetaPerms({@Default(true) bool paymentStep, @Default(true) bool autoInvoice}) = _MetaPerms;

  factory MetaPerms.fromJson(Map<String, dynamic> json) => _$MetaPermsFromJson(json);
}

/// What the server accepts for an upload (orders.php meta "pod" / "receipt"): size limit and file types.
@freezed
abstract class FileRule with _$FileRule {
  const factory FileRule({@Default(10485760) int maxBytes, @Default(<String>['pdf']) List<String> types}) = _FileRule;

  factory FileRule.fromJson(Map<String, dynamic> json) => _$FileRuleFromJson(json);
}

@freezed
abstract class MetaAppCaps with _$MetaAppCaps {
  const factory MetaAppCaps({@Default(false) bool setPrices, @Default(false) bool bulk}) = _MetaAppCaps;

  factory MetaAppCaps.fromJson(Map<String, dynamic> json) => _$MetaAppCapsFromJson(json);
}

@freezed
abstract class MetaReturns with _$MetaReturns {
  const factory MetaReturns({@Default(false) bool canDecide, @Default(0) int awaiting}) = _MetaReturns;

  factory MetaReturns.fromJson(Map<String, dynamic> json) => _$MetaReturnsFromJson(json);
}

@freezed
abstract class MetaCounts with _$MetaCounts {
  const factory MetaCounts({@Default(MetaCount()) MetaCount pending}) = _MetaCounts;

  factory MetaCounts.fromJson(Map<String, dynamic> json) => _$MetaCountsFromJson(json);
}

@freezed
abstract class MetaCount with _$MetaCount {
  const factory MetaCount({@Default(0) int count}) = _MetaCount;

  factory MetaCount.fromJson(Map<String, dynamic> json) => _$MetaCountFromJson(json);
}

@freezed
abstract class MetaMe with _$MetaMe {
  const factory MetaMe({
    required String username,
    required String kind, // rohan | hpcl | admin
    @Default('zone') String level,
    @Default(<String>[]) List<String> zones,
    @Default(false) bool hsuper,
    @Default('') String sapCode,
  }) = _MetaMe;

  factory MetaMe.fromJson(Map<String, dynamic> json) => _$MetaMeFromJson(json);
}

@freezed
abstract class ProductInfo with _$ProductInfo {
  const factory ProductInfo({
    required String name,
    @Default('') String brand,
    @Default('') String brandName,
    @Default(1) int perCarton,
    @Default(20) int litres,
  }) = _ProductInfo;

  factory ProductInfo.fromJson(Map<String, dynamic> json) => _$ProductInfoFromJson(json);
}

@freezed
abstract class PriceInfo with _$PriceInfo {
  const factory PriceInfo({required String item, double? rate, @Default(false) bool gstSet}) = _PriceInfo;

  factory PriceInfo.fromJson(Map<String, dynamic> json) => _$PriceInfoFromJson(json);
}

@freezed
abstract class StockInfo with _$StockInfo {
  const factory StockInfo({required String item, int? ea}) = _StockInfo;

  factory StockInfo.fromJson(Map<String, dynamic> json) => _$StockInfoFromJson(json);
}

/// orders.php `quote`: the server's working of the form (nothing saved).
@freezed
abstract class Quote with _$Quote {
  const factory Quote({
    required String date,
    @Default(false) bool dateEditable,
    String? dateError,
    @Default(false) bool sapFixed,
    QuoteOutlet? outlet,
    String? sapError,
    @Default(<QuoteLine>[]) List<QuoteLine> lines,
    required QuoteTotals totals,
    @Default(<String, String>{}) Map<String, String> submitErrors,
    @Default(false) bool canSubmit,
    @Default('') String approversText,
    @Default(false) bool finalOnSubmit,
  }) = _Quote;

  factory Quote.fromJson(Map<String, dynamic> json) => _$QuoteFromJson(json);
}

@freezed
abstract class QuoteOutlet with _$QuoteOutlet {
  const factory QuoteOutlet({
    required String sapCode,
    @Default('') String zone,
    @Default('') String state,
    @Default('') String ro,
    @Default('') String outlet,
    @Default('') String district,
    @Default('') String salesArea,
    @Default('') String address,
    @Default('') String phone,
    @Default('') String pincode,
    @Default('') String gstin,
  }) = _QuoteOutlet;

  factory QuoteOutlet.fromJson(Map<String, dynamic> json) => _$QuoteOutletFromJson(json);
}

@freezed
abstract class QuoteLine with _$QuoteLine {
  const factory QuoteLine({
    required String item,
    @Default('EA') String unit, // EA | cartons
    @Default(1) int perCarton,
    @Default(20) int litresPerEa,
    int? qty, // in [unit]
    @Default(0) int paid, // EA ordered and billed
    @Default(0) int foc, // free EA on top
    @Default(0) int ea, // paid + foc
    @Default(0) int vol,
    double? dlp, // rate per EA incl. GST
    double? amount,
    @Default(0) int min, // in [unit]
    int? available,
    String? error,
    String? minError,
  }) = _QuoteLine;

  factory QuoteLine.fromJson(Map<String, dynamic> json) => _$QuoteLineFromJson(json);
}

@freezed
abstract class QuoteTotals with _$QuoteTotals {
  const factory QuoteTotals({
    @Default(0) int paid,
    @Default(0) int foc,
    @Default(0) int ea,
    @Default(0) int vol,
    @Default(0.0) double amount,
  }) = _QuoteTotals;

  factory QuoteTotals.fromJson(Map<String, dynamic> json) => _$QuoteTotalsFromJson(json);
}

/// An order as orders.php returns it (ordFormat + get's extras). Only the fields the app uses.
@freezed
abstract class Order with _$Order {
  const factory Order({
    required int id,
    required String ref,
    required String status, // draft | pending | approved | rejected
    @Default('so') String docType, // so (placed by Rohan) | invoice (placed by HPCL)
    @Default('') String deliveryStage, // '' | transit | delivered
    String? orderDate,
    String? sapCode,
    String? outlet,
    String? zone,
    String? state,
    String? ro,
    String? district,
    String? salesArea,
    String? remarks,
    @Default(0) int totalEa,
    @Default(0) int totalVol,
    @Default(<OrderItem>[]) List<OrderItem> items,
    @Default('') String createdBy,
    String? createdByName,
    String? createdAt,
    String? submittedAt,
    String? decidedByName,
    String? decidedAt,
    String? reviewComment,
    @Default('') String approversLabel,
    String? updatedAt,
    @Default(false) bool taxInv,
    @Default(false) bool hasReceipt,
    String? voucherNo,
    String? invoiceNo,
    OrderPay? pay,
    @Default(false) bool hasInvoiceFile,
    @Default('auto') String invoiceMode,
    Map<String, dynamic>? invoiceEdits, // corrections made to the generated Tax Invoice (null = none)
    OrderFile? receipt, // only from "get"
    OrderFile? pod,
    OrderFile? invoiceFile,
    OrderReturn? ret,
    @Default(OrderCaps()) OrderCaps can,
    @Default(<OrderEvent>[]) List<OrderEvent> events, // only from "get"
    /// only from "get" with figures=1: the lines as the order page and the review show them (rates, amounts, FOC notes: display texts from the server)
    Map<String, dynamic>? figures,
  }) = _Order;

  factory Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);
}

/// What this user may do with the order (orders.php ordCaps). The app shows only these actions; the server checks them again.
@freezed
abstract class OrderCaps with _$OrderCaps {
  const factory OrderCaps({
    @Default(false) bool edit,
    @Default(false) bool correct,
    @Default(false) bool submit,
    @Default(false) bool delete,
    @Default(false) bool decide,
    @Default(false) bool payConfirm,
    @Default(false) bool payReject,
    @Default(false) bool uploadReceipt,
    @Default(false) bool uploadPod,
    @Default(false) bool uploadInvoice,
    @Default(false) bool returnRequest,
    /// the documents orders.php doc_pdf makes for this user (the web's Sales Order / Tax Invoice buttons)
    @Default(false) bool salesOrder,
    @Default(false) bool taxInvoice,
    /// the generated Tax Invoice may be corrected (the web's "Edit invoice")
    @Default(false) bool editInvoice,
  }) = _OrderCaps;

  factory OrderCaps.fromJson(Map<String, dynamic> json) => _$OrderCapsFromJson(json);
}

/// An uploaded file of an order (orders.php ordFileInfo).
@freezed
abstract class OrderFile with _$OrderFile {
  const factory OrderFile({required String name, @Default(0) int size, @Default('') String mime, String? uploadedByName, String? createdAt}) = _OrderFile;

  factory OrderFile.fromJson(Map<String, dynamic> json) => _$OrderFileFromJson(json);
}

/// The latest return request of an order (ordRetRow), also a row of the Returns page (with the order's fields and can_decide).
@freezed
abstract class OrderReturn with _$OrderReturn {
  const factory OrderReturn({
    required int id,
    @Default(0) int orderId,
    required String status, // pending | approved | rejected
    @Default('') String reason,
    @Default('') String creditNote,
    @Default('') String requestedByName,
    String? requestedOrg,
    String? requestedAt,
    String? decidedByName,
    String? decidedAt,
    String? decisionComment,
    // Returns page only
    String? ref,
    String? outlet,
    String? roCode,
    String? orderDate,
    @Default(0) int totalEa,
    @Default(0) int totalVol,
    @Default(false) bool canDecide,
  }) = _OrderReturn;

  factory OrderReturn.fromJson(Map<String, dynamic> json) => _$OrderReturnFromJson(json);
}

@freezed
abstract class OrderPay with _$OrderPay {
  const factory OrderPay({required String status, @Default('') String utr, @Default('') String reason, @Default('') String by, @Default('') String at}) = _OrderPay;

  factory OrderPay.fromJson(Map<String, dynamic> json) => _$OrderPayFromJson(json);
}

@freezed
abstract class OrderEvent with _$OrderEvent {
  const factory OrderEvent({
    required String action,
    String? fromStatus,
    String? toStatus,
    @Default('') String username,
    @Default('') String userLabel,
    String? org,
    String? comment,
    @Default('') String createdAt,
  }) = _OrderEvent;

  factory OrderEvent.fromJson(Map<String, dynamic> json) => _$OrderEventFromJson(json);
}

/// One page of orders.php "list" (limit / offset).
class OrdersPage {
  const OrdersPage(this.orders, this.hasMore);
  final List<Order> orders;
  final bool hasMore;
}

@freezed
abstract class OrderItem with _$OrderItem {
  const factory OrderItem({
    required String item,
    @Default(0) int ea,
    @Default(0) int vol,
    @Default(0) int foc,
    int? paid,
    double? rate,
    double? gst,
  }) = _OrderItem;

  factory OrderItem.fromJson(Map<String, dynamic> json) => _$OrderItemFromJson(json);
}
