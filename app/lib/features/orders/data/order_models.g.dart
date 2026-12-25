// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OrdersMeta _$OrdersMetaFromJson(Map<String, dynamic> json) => _OrdersMeta(
  me: MetaMe.fromJson(json['me'] as Map<String, dynamic>),
  products:
      (json['products'] as List<dynamic>?)
          ?.map((e) => ProductInfo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ProductInfo>[],
  prices:
      (json['prices'] as List<dynamic>?)
          ?.map((e) => PriceInfo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <PriceInfo>[],
  stock:
      (json['stock'] as List<dynamic>?)
          ?.map((e) => StockInfo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <StockInfo>[],
  stockEnabled: json['stock_enabled'] as bool? ?? false,
  zones: json['zones'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  perms: json['perms'] == null
      ? const MetaPerms()
      : MetaPerms.fromJson(json['perms'] as Map<String, dynamic>),
  awaiting: json['awaiting'] == null
      ? const MetaCount()
      : MetaCount.fromJson(json['awaiting'] as Map<String, dynamic>),
  counts: json['counts'] == null
      ? const MetaCounts()
      : MetaCounts.fromJson(json['counts'] as Map<String, dynamic>),
  pod: json['pod'] == null
      ? const FileRule()
      : FileRule.fromJson(json['pod'] as Map<String, dynamic>),
  receipt: json['receipt'] == null
      ? const FileRule()
      : FileRule.fromJson(json['receipt'] as Map<String, dynamic>),
  ret: json['ret'] == null
      ? const MetaReturns()
      : MetaReturns.fromJson(json['ret'] as Map<String, dynamic>),
  appCaps: json['app_caps'] == null
      ? const MetaAppCaps()
      : MetaAppCaps.fromJson(json['app_caps'] as Map<String, dynamic>),
  focEdit: json['foc_edit'] as bool? ?? false,
  rateFoc: json['rate_foc'] as bool? ?? false,
  focAnn: json['foc_ann'] == null
      ? null
      : FocAnn.fromJson(json['foc_ann'] as Map<String, dynamic>),
);

Map<String, dynamic> _$OrdersMetaToJson(_OrdersMeta instance) =>
    <String, dynamic>{
      'me': instance.me.toJson(),
      'products': instance.products.map((e) => e.toJson()).toList(),
      'prices': instance.prices.map((e) => e.toJson()).toList(),
      'stock': instance.stock.map((e) => e.toJson()).toList(),
      'stock_enabled': instance.stockEnabled,
      'zones': instance.zones,
      'perms': instance.perms.toJson(),
      'awaiting': instance.awaiting.toJson(),
      'counts': instance.counts.toJson(),
      'pod': instance.pod.toJson(),
      'receipt': instance.receipt.toJson(),
      'ret': instance.ret.toJson(),
      'app_caps': instance.appCaps.toJson(),
      'foc_edit': instance.focEdit,
      'rate_foc': instance.rateFoc,
      'foc_ann': instance.focAnn?.toJson(),
    };

_FocAnn _$FocAnnFromJson(Map<String, dynamic> json) => _FocAnn(
  v: (json['v'] as num?)?.toInt() ?? 0,
  at: json['at'] as String? ?? '',
);

Map<String, dynamic> _$FocAnnToJson(_FocAnn instance) => <String, dynamic>{
  'v': instance.v,
  'at': instance.at,
};

_MetaPerms _$MetaPermsFromJson(Map<String, dynamic> json) => _MetaPerms(
  paymentStep: json['payment_step'] as bool? ?? true,
  autoInvoice: json['auto_invoice'] as bool? ?? true,
);

Map<String, dynamic> _$MetaPermsToJson(_MetaPerms instance) =>
    <String, dynamic>{
      'payment_step': instance.paymentStep,
      'auto_invoice': instance.autoInvoice,
    };

_FileRule _$FileRuleFromJson(Map<String, dynamic> json) => _FileRule(
  maxBytes: (json['max_bytes'] as num?)?.toInt() ?? 10485760,
  types:
      (json['types'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>['pdf'],
);

Map<String, dynamic> _$FileRuleToJson(_FileRule instance) => <String, dynamic>{
  'max_bytes': instance.maxBytes,
  'types': instance.types,
};

_MetaAppCaps _$MetaAppCapsFromJson(Map<String, dynamic> json) => _MetaAppCaps(
  setPrices: json['set_prices'] as bool? ?? false,
  bulk: json['bulk'] as bool? ?? false,
);

Map<String, dynamic> _$MetaAppCapsToJson(_MetaAppCaps instance) =>
    <String, dynamic>{'set_prices': instance.setPrices, 'bulk': instance.bulk};

_MetaReturns _$MetaReturnsFromJson(Map<String, dynamic> json) => _MetaReturns(
  canDecide: json['can_decide'] as bool? ?? false,
  awaiting: (json['awaiting'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$MetaReturnsToJson(_MetaReturns instance) =>
    <String, dynamic>{
      'can_decide': instance.canDecide,
      'awaiting': instance.awaiting,
    };

_MetaCounts _$MetaCountsFromJson(Map<String, dynamic> json) => _MetaCounts(
  pending: json['pending'] == null
      ? const MetaCount()
      : MetaCount.fromJson(json['pending'] as Map<String, dynamic>),
);

Map<String, dynamic> _$MetaCountsToJson(_MetaCounts instance) =>
    <String, dynamic>{'pending': instance.pending.toJson()};

_MetaCount _$MetaCountFromJson(Map<String, dynamic> json) =>
    _MetaCount(count: (json['count'] as num?)?.toInt() ?? 0);

Map<String, dynamic> _$MetaCountToJson(_MetaCount instance) =>
    <String, dynamic>{'count': instance.count};

_MetaMe _$MetaMeFromJson(Map<String, dynamic> json) => _MetaMe(
  username: json['username'] as String,
  kind: json['kind'] as String,
  level: json['level'] as String? ?? 'zone',
  zones:
      (json['zones'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  hsuper: json['hsuper'] as bool? ?? false,
  sapCode: json['sap_code'] as String? ?? '',
  ros:
      (json['ros'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  ast:
      (json['ast'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
);

Map<String, dynamic> _$MetaMeToJson(_MetaMe instance) => <String, dynamic>{
  'username': instance.username,
  'kind': instance.kind,
  'level': instance.level,
  'zones': instance.zones,
  'hsuper': instance.hsuper,
  'sap_code': instance.sapCode,
  'ros': instance.ros,
  'ast': instance.ast,
};

_ProductInfo _$ProductInfoFromJson(Map<String, dynamic> json) => _ProductInfo(
  name: json['name'] as String,
  brand: json['brand'] as String? ?? '',
  brandName: json['brand_name'] as String? ?? '',
  perCarton: (json['per_carton'] as num?)?.toInt() ?? 1,
  litres: (json['litres'] as num?)?.toInt() ?? 20,
);

Map<String, dynamic> _$ProductInfoToJson(_ProductInfo instance) =>
    <String, dynamic>{
      'name': instance.name,
      'brand': instance.brand,
      'brand_name': instance.brandName,
      'per_carton': instance.perCarton,
      'litres': instance.litres,
    };

_PriceInfo _$PriceInfoFromJson(Map<String, dynamic> json) => _PriceInfo(
  item: json['item'] as String,
  rate: (json['rate'] as num?)?.toDouble(),
  gstSet: json['gst_set'] as bool? ?? false,
);

Map<String, dynamic> _$PriceInfoToJson(_PriceInfo instance) =>
    <String, dynamic>{
      'item': instance.item,
      'rate': instance.rate,
      'gst_set': instance.gstSet,
    };

_StockInfo _$StockInfoFromJson(Map<String, dynamic> json) =>
    _StockInfo(item: json['item'] as String, ea: (json['ea'] as num?)?.toInt());

Map<String, dynamic> _$StockInfoToJson(_StockInfo instance) =>
    <String, dynamic>{'item': instance.item, 'ea': instance.ea};

_Quote _$QuoteFromJson(Map<String, dynamic> json) => _Quote(
  date: json['date'] as String,
  dateEditable: json['date_editable'] as bool? ?? false,
  dateError: json['date_error'] as String?,
  sapFixed: json['sap_fixed'] as bool? ?? false,
  outlet: json['outlet'] == null
      ? null
      : QuoteOutlet.fromJson(json['outlet'] as Map<String, dynamic>),
  sapError: json['sap_error'] as String?,
  lines:
      (json['lines'] as List<dynamic>?)
          ?.map((e) => QuoteLine.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <QuoteLine>[],
  totals: QuoteTotals.fromJson(json['totals'] as Map<String, dynamic>),
  submitErrors:
      (json['submit_errors'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const <String, String>{},
  canSubmit: json['can_submit'] as bool? ?? false,
  approversText: json['approvers_text'] as String? ?? '',
  finalOnSubmit: json['final_on_submit'] as bool? ?? false,
  rateFoc: json['rate_foc'] as bool? ?? false,
);

Map<String, dynamic> _$QuoteToJson(_Quote instance) => <String, dynamic>{
  'date': instance.date,
  'date_editable': instance.dateEditable,
  'date_error': instance.dateError,
  'sap_fixed': instance.sapFixed,
  'outlet': instance.outlet?.toJson(),
  'sap_error': instance.sapError,
  'lines': instance.lines.map((e) => e.toJson()).toList(),
  'totals': instance.totals.toJson(),
  'submit_errors': instance.submitErrors,
  'can_submit': instance.canSubmit,
  'approvers_text': instance.approversText,
  'final_on_submit': instance.finalOnSubmit,
  'rate_foc': instance.rateFoc,
};

_QuoteOutlet _$QuoteOutletFromJson(Map<String, dynamic> json) => _QuoteOutlet(
  sapCode: json['sap_code'] as String,
  zone: json['zone'] as String? ?? '',
  state: json['state'] as String? ?? '',
  ro: json['ro'] as String? ?? '',
  outlet: json['outlet'] as String? ?? '',
  district: json['district'] as String? ?? '',
  salesArea: json['sales_area'] as String? ?? '',
  address: json['address'] as String? ?? '',
  phone: json['phone'] as String? ?? '',
  pincode: json['pincode'] as String? ?? '',
  gstin: json['gstin'] as String? ?? '',
);

Map<String, dynamic> _$QuoteOutletToJson(_QuoteOutlet instance) =>
    <String, dynamic>{
      'sap_code': instance.sapCode,
      'zone': instance.zone,
      'state': instance.state,
      'ro': instance.ro,
      'outlet': instance.outlet,
      'district': instance.district,
      'sales_area': instance.salesArea,
      'address': instance.address,
      'phone': instance.phone,
      'pincode': instance.pincode,
      'gstin': instance.gstin,
    };

_QuoteLine _$QuoteLineFromJson(Map<String, dynamic> json) => _QuoteLine(
  item: json['item'] as String,
  unit: json['unit'] as String? ?? 'EA',
  perCarton: (json['per_carton'] as num?)?.toInt() ?? 1,
  litresPerEa: (json['litres_per_ea'] as num?)?.toInt() ?? 20,
  qty: (json['qty'] as num?)?.toInt(),
  paid: (json['paid'] as num?)?.toInt() ?? 0,
  foc: (json['foc'] as num?)?.toInt() ?? 0,
  ea: (json['ea'] as num?)?.toInt() ?? 0,
  vol: (json['vol'] as num?)?.toInt() ?? 0,
  dlp: (json['dlp'] as num?)?.toDouble(),
  amount: (json['amount'] as num?)?.toDouble(),
  min: (json['min'] as num?)?.toInt() ?? 0,
  available: (json['available'] as num?)?.toInt(),
  error: json['error'] as String?,
  minError: json['min_error'] as String?,
  focEditable: json['foc_editable'] as bool? ?? false,
  manualFoc: json['manual_foc'] as bool? ?? false,
  finalRate: json['final'] as String?,
  gst: json['gst'] as String?,
  save: json['save'] as Map<String, dynamic>? ?? const <String, dynamic>{},
);

Map<String, dynamic> _$QuoteLineToJson(_QuoteLine instance) =>
    <String, dynamic>{
      'item': instance.item,
      'unit': instance.unit,
      'per_carton': instance.perCarton,
      'litres_per_ea': instance.litresPerEa,
      'qty': instance.qty,
      'paid': instance.paid,
      'foc': instance.foc,
      'ea': instance.ea,
      'vol': instance.vol,
      'dlp': instance.dlp,
      'amount': instance.amount,
      'min': instance.min,
      'available': instance.available,
      'error': instance.error,
      'min_error': instance.minError,
      'foc_editable': instance.focEditable,
      'manual_foc': instance.manualFoc,
      'final': instance.finalRate,
      'gst': instance.gst,
      'save': instance.save,
    };

_QuoteTotals _$QuoteTotalsFromJson(Map<String, dynamic> json) => _QuoteTotals(
  paid: (json['paid'] as num?)?.toInt() ?? 0,
  foc: (json['foc'] as num?)?.toInt() ?? 0,
  ea: (json['ea'] as num?)?.toInt() ?? 0,
  vol: (json['vol'] as num?)?.toInt() ?? 0,
  amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
);

Map<String, dynamic> _$QuoteTotalsToJson(_QuoteTotals instance) =>
    <String, dynamic>{
      'paid': instance.paid,
      'foc': instance.foc,
      'ea': instance.ea,
      'vol': instance.vol,
      'amount': instance.amount,
    };

_Order _$OrderFromJson(Map<String, dynamic> json) => _Order(
  id: (json['id'] as num).toInt(),
  ref: json['ref'] as String,
  status: json['status'] as String,
  docType: json['doc_type'] as String? ?? 'so',
  deliveryStage: json['delivery_stage'] as String? ?? '',
  orderDate: json['order_date'] as String?,
  sapCode: json['sap_code'] as String?,
  outlet: json['outlet'] as String?,
  zone: json['zone'] as String?,
  state: json['state'] as String?,
  ro: json['ro'] as String?,
  district: json['district'] as String?,
  salesArea: json['sales_area'] as String?,
  remarks: json['remarks'] as String?,
  totalEa: (json['total_ea'] as num?)?.toInt() ?? 0,
  totalVol: (json['total_vol'] as num?)?.toInt() ?? 0,
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <OrderItem>[],
  createdBy: json['created_by'] as String? ?? '',
  createdByName: json['created_by_name'] as String?,
  createdAt: json['created_at'] as String?,
  submittedAt: json['submitted_at'] as String?,
  decidedByName: json['decided_by_name'] as String?,
  decidedAt: json['decided_at'] as String?,
  reviewComment: json['review_comment'] as String?,
  approversLabel: json['approvers_label'] as String? ?? '',
  updatedAt: json['updated_at'] as String?,
  taxInv: json['tax_inv'] as bool? ?? false,
  hasReceipt: json['has_receipt'] as bool? ?? false,
  hasPod: json['has_pod'] as bool? ?? false,
  tataFlow: json['tata_flow'] as bool? ?? false,
  split: json['split'] as bool? ?? false,
  voucherNo: json['voucher_no'] as String?,
  invoiceNo: json['invoice_no'] as String?,
  voucherNo2: json['voucher_no2'] as String?,
  invoiceNo2: json['invoice_no2'] as String?,
  pay: json['pay'] == null
      ? null
      : OrderPay.fromJson(json['pay'] as Map<String, dynamic>),
  payTotal: (json['pay_total'] as num?)?.toDouble(),
  hasInvoiceFile: json['has_invoice_file'] as bool? ?? false,
  invoiceMode: json['invoice_mode'] as String? ?? 'auto',
  invoiceEdits: json['invoice_edits'] as Map<String, dynamic>?,
  receipt: json['receipt'] == null
      ? null
      : OrderFile.fromJson(json['receipt'] as Map<String, dynamic>),
  pod: json['pod'] == null
      ? null
      : OrderFile.fromJson(json['pod'] as Map<String, dynamic>),
  invoiceFile: json['invoice_file'] == null
      ? null
      : OrderFile.fromJson(json['invoice_file'] as Map<String, dynamic>),
  ret: json['ret'] == null
      ? null
      : OrderReturn.fromJson(json['ret'] as Map<String, dynamic>),
  can: json['can'] == null
      ? const OrderCaps()
      : OrderCaps.fromJson(json['can'] as Map<String, dynamic>),
  events:
      (json['events'] as List<dynamic>?)
          ?.map((e) => OrderEvent.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <OrderEvent>[],
  figures: json['figures'] as Map<String, dynamic>?,
);

Map<String, dynamic> _$OrderToJson(_Order instance) => <String, dynamic>{
  'id': instance.id,
  'ref': instance.ref,
  'status': instance.status,
  'doc_type': instance.docType,
  'delivery_stage': instance.deliveryStage,
  'order_date': instance.orderDate,
  'sap_code': instance.sapCode,
  'outlet': instance.outlet,
  'zone': instance.zone,
  'state': instance.state,
  'ro': instance.ro,
  'district': instance.district,
  'sales_area': instance.salesArea,
  'remarks': instance.remarks,
  'total_ea': instance.totalEa,
  'total_vol': instance.totalVol,
  'items': instance.items.map((e) => e.toJson()).toList(),
  'created_by': instance.createdBy,
  'created_by_name': instance.createdByName,
  'created_at': instance.createdAt,
  'submitted_at': instance.submittedAt,
  'decided_by_name': instance.decidedByName,
  'decided_at': instance.decidedAt,
  'review_comment': instance.reviewComment,
  'approvers_label': instance.approversLabel,
  'updated_at': instance.updatedAt,
  'tax_inv': instance.taxInv,
  'has_receipt': instance.hasReceipt,
  'has_pod': instance.hasPod,
  'tata_flow': instance.tataFlow,
  'split': instance.split,
  'voucher_no': instance.voucherNo,
  'invoice_no': instance.invoiceNo,
  'voucher_no2': instance.voucherNo2,
  'invoice_no2': instance.invoiceNo2,
  'pay': instance.pay?.toJson(),
  'pay_total': instance.payTotal,
  'has_invoice_file': instance.hasInvoiceFile,
  'invoice_mode': instance.invoiceMode,
  'invoice_edits': instance.invoiceEdits,
  'receipt': instance.receipt?.toJson(),
  'pod': instance.pod?.toJson(),
  'invoice_file': instance.invoiceFile?.toJson(),
  'ret': instance.ret?.toJson(),
  'can': instance.can.toJson(),
  'events': instance.events.map((e) => e.toJson()).toList(),
  'figures': instance.figures,
};

_OrderCaps _$OrderCapsFromJson(Map<String, dynamic> json) => _OrderCaps(
  edit: json['edit'] as bool? ?? false,
  correct: json['correct'] as bool? ?? false,
  submit: json['submit'] as bool? ?? false,
  delete: json['delete'] as bool? ?? false,
  decide: json['decide'] as bool? ?? false,
  payConfirm: json['pay_confirm'] as bool? ?? false,
  payReject: json['pay_reject'] as bool? ?? false,
  payProceed: json['pay_proceed'] as bool? ?? false,
  payBalance: json['pay_balance'] as bool? ?? false,
  uploadReceipt: json['upload_receipt'] as bool? ?? false,
  uploadPod: json['upload_pod'] as bool? ?? false,
  uploadInvoice: json['upload_invoice'] as bool? ?? false,
  returnRequest: json['return_request'] as bool? ?? false,
  salesOrder: json['sales_order'] as bool? ?? false,
  taxInvoice: json['tax_invoice'] as bool? ?? false,
  editInvoice: json['edit_invoice'] as bool? ?? false,
);

Map<String, dynamic> _$OrderCapsToJson(_OrderCaps instance) =>
    <String, dynamic>{
      'edit': instance.edit,
      'correct': instance.correct,
      'submit': instance.submit,
      'delete': instance.delete,
      'decide': instance.decide,
      'pay_confirm': instance.payConfirm,
      'pay_reject': instance.payReject,
      'pay_proceed': instance.payProceed,
      'pay_balance': instance.payBalance,
      'upload_receipt': instance.uploadReceipt,
      'upload_pod': instance.uploadPod,
      'upload_invoice': instance.uploadInvoice,
      'return_request': instance.returnRequest,
      'sales_order': instance.salesOrder,
      'tax_invoice': instance.taxInvoice,
      'edit_invoice': instance.editInvoice,
    };

_OrderFile _$OrderFileFromJson(Map<String, dynamic> json) => _OrderFile(
  name: json['name'] as String,
  size: (json['size'] as num?)?.toInt() ?? 0,
  mime: json['mime'] as String? ?? '',
  uploadedByName: json['uploaded_by_name'] as String?,
  createdAt: json['created_at'] as String?,
);

Map<String, dynamic> _$OrderFileToJson(_OrderFile instance) =>
    <String, dynamic>{
      'name': instance.name,
      'size': instance.size,
      'mime': instance.mime,
      'uploaded_by_name': instance.uploadedByName,
      'created_at': instance.createdAt,
    };

_OrderReturn _$OrderReturnFromJson(Map<String, dynamic> json) => _OrderReturn(
  id: (json['id'] as num).toInt(),
  orderId: (json['order_id'] as num?)?.toInt() ?? 0,
  status: json['status'] as String,
  reason: json['reason'] as String? ?? '',
  creditNote: json['credit_note'] as String? ?? '',
  requestedByName: json['requested_by_name'] as String? ?? '',
  requestedOrg: json['requested_org'] as String?,
  requestedAt: json['requested_at'] as String?,
  decidedByName: json['decided_by_name'] as String?,
  decidedAt: json['decided_at'] as String?,
  decisionComment: json['decision_comment'] as String?,
  ref: json['ref'] as String?,
  outlet: json['outlet'] as String?,
  roCode: json['ro_code'] as String?,
  orderDate: json['order_date'] as String?,
  totalEa: (json['total_ea'] as num?)?.toInt() ?? 0,
  totalVol: (json['total_vol'] as num?)?.toInt() ?? 0,
  canDecide: json['can_decide'] as bool? ?? false,
);

Map<String, dynamic> _$OrderReturnToJson(_OrderReturn instance) =>
    <String, dynamic>{
      'id': instance.id,
      'order_id': instance.orderId,
      'status': instance.status,
      'reason': instance.reason,
      'credit_note': instance.creditNote,
      'requested_by_name': instance.requestedByName,
      'requested_org': instance.requestedOrg,
      'requested_at': instance.requestedAt,
      'decided_by_name': instance.decidedByName,
      'decided_at': instance.decidedAt,
      'decision_comment': instance.decisionComment,
      'ref': instance.ref,
      'outlet': instance.outlet,
      'ro_code': instance.roCode,
      'order_date': instance.orderDate,
      'total_ea': instance.totalEa,
      'total_vol': instance.totalVol,
      'can_decide': instance.canDecide,
    };

_OrderPay _$OrderPayFromJson(Map<String, dynamic> json) => _OrderPay(
  status: json['status'] as String,
  utr: json['utr'] as String? ?? '',
  reason: json['reason'] as String? ?? '',
  by: json['by'] as String? ?? '',
  at: json['at'] as String? ?? '',
  amount: (json['amount'] as num?)?.toDouble(),
  total: (json['total'] as num?)?.toDouble(),
  short: json['short'] as bool? ?? false,
  shortReason: json['short_reason'] as String? ?? '',
  shortBy: json['short_by'] as String? ?? '',
  shortAt: json['short_at'] as String? ?? '',
);

Map<String, dynamic> _$OrderPayToJson(_OrderPay instance) => <String, dynamic>{
  'status': instance.status,
  'utr': instance.utr,
  'reason': instance.reason,
  'by': instance.by,
  'at': instance.at,
  'amount': instance.amount,
  'total': instance.total,
  'short': instance.short,
  'short_reason': instance.shortReason,
  'short_by': instance.shortBy,
  'short_at': instance.shortAt,
};

_OrderEvent _$OrderEventFromJson(Map<String, dynamic> json) => _OrderEvent(
  action: json['action'] as String,
  fromStatus: json['from_status'] as String?,
  toStatus: json['to_status'] as String?,
  username: json['username'] as String? ?? '',
  userLabel: json['user_label'] as String? ?? '',
  org: json['org'] as String?,
  comment: json['comment'] as String?,
  createdAt: json['created_at'] as String? ?? '',
);

Map<String, dynamic> _$OrderEventToJson(_OrderEvent instance) =>
    <String, dynamic>{
      'action': instance.action,
      'from_status': instance.fromStatus,
      'to_status': instance.toStatus,
      'username': instance.username,
      'user_label': instance.userLabel,
      'org': instance.org,
      'comment': instance.comment,
      'created_at': instance.createdAt,
    };

_OrderItem _$OrderItemFromJson(Map<String, dynamic> json) => _OrderItem(
  item: json['item'] as String,
  ea: (json['ea'] as num?)?.toInt() ?? 0,
  vol: (json['vol'] as num?)?.toInt() ?? 0,
  foc: (json['foc'] as num?)?.toInt() ?? 0,
  paid: (json['paid'] as num?)?.toInt(),
  rate: (json['rate'] as num?)?.toDouble(),
  gst: (json['gst'] as num?)?.toDouble(),
  direct: json['direct'] as bool? ?? false,
);

Map<String, dynamic> _$OrderItemToJson(_OrderItem instance) =>
    <String, dynamic>{
      'item': instance.item,
      'ea': instance.ea,
      'vol': instance.vol,
      'foc': instance.foc,
      'paid': instance.paid,
      'rate': instance.rate,
      'gst': instance.gst,
      'direct': instance.direct,
    };
