import 'package:material_ui/material_ui.dart';

import '../data/order_models.dart';

/// The web's wording (orders.js ST_LBL, STAGE_LBL, EVT_LBL, INV_EVT_LBL, evtLabel): display only.
const statusLabel = {'draft': 'Draft', 'pending': 'Pending approval', 'approved': 'Approved', 'rejected': 'Rejected'};
const stageLabel = {'transit': 'In transit', 'delivered': 'Delivered'};
const _evt = {
  'payment_short': 'Short payment', 'payment_balance': 'Balance payment received', 'payment_proceeded': 'Proceeded with a short payment',
  'payment_confirmed': 'Payment confirmed', 'payment_rejected': 'Payment rejected', 'foc_edited': 'FOC changed at review', 'created': 'Draft created',
  'edited': 'Edited', 'submitted': 'Submitted for approval', 'approved': 'Approved', 'rejected': 'Rejected', 'so_generated': 'Sales Order Generated',
  'return_requested': 'Return requested', 'return_approved': 'Return approved', 'return_rejected': 'Return rejected', 'transit': 'Transit',
  'receipt_uploaded': 'Payment Receipt', 'pod_uploaded': 'Proof of Delivery', 'invoice_uploaded': 'Tax Invoice (uploaded)', 'delivered': 'Delivery Confirmed',
};
const _invEvt = {
  'created': 'Order placed by HPCL', 'submitted': 'Sent to Super Admin for confirmation', 'approved': 'Confirmed by Superadmin',
  'rejected': 'Rejected by Superadmin', 'so_generated': 'Sales Order & Tax Invoice Generated',
};

/// The one step of an approved order this user can act on now, in the order of the flow as the portal's timeline shows it.
/// HP DEF: confirm payment -> payment receipt -> Proof of Delivery. Tata: Proof of Delivery -> confirm payment -> payment receipt.
/// Returns 'confirm', 'payment' (the receipt), 'pod' or null. The server decides what is allowed (Order.can);
/// this only keeps the later steps out of sight until their turn.
String? nextStep(Order o) {
  if (o.status != 'approved') return null;
  final c = o.can;
  final mine = {
    'confirm': c.payConfirm || c.payReject || c.payProceed,
    'payment': c.uploadReceipt && o.receipt == null,
    'pod': c.uploadPod && o.pod == null,
  };
  for (final s in o.tataFlow ? const ['pod', 'confirm', 'payment'] : const ['confirm', 'payment', 'pod']) {
    if (mine[s]!) return s;
  }
  return null;
}

String eventLabel(Order o, String action, {String invoiceMode = 'auto'}) {
  final inv = o.docType == 'invoice';
  if (inv && action == 'so_generated' && invoiceMode == 'manual') return 'Sales Order Generated';
  if (inv && _invEvt[action] != null) return _invEvt[action]!;
  if (!inv && o.taxInv && action == 'so_generated' && invoiceMode != 'manual') return 'Sales Order & Tax Invoice Generated';
  return _evt[action] ?? action;
}

const _orgLabel = {'rohan': 'Rohan Energy', 'hpcl': 'HPCL'};
String orgLabel(String? org) => _orgLabel[org] ?? (org ?? '');

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, required this.bg});
  final String text;
  final Color color, bg;

  factory Pill.status(String s) => switch (s) {
        'draft' => Pill(statusLabel[s]!, color: const Color(0xFF374151), bg: const Color(0xFFF3F4F6)),
        'pending' => Pill(statusLabel[s]!, color: const Color(0xFF92400E), bg: const Color(0xFFFEF3C7)),
        'approved' => Pill(statusLabel[s]!, color: const Color(0xFF03543F), bg: const Color(0xFFDEF7EC)),
        'rejected' => Pill(statusLabel[s]!, color: const Color(0xFF9B1C1C), bg: const Color(0xFFFDE8E8)),
        _ => Pill(s, color: const Color(0xFF374151), bg: const Color(0xFFF3F4F6)),
      };

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

/// Status, delivery stage and payment of an order, as pills.
List<Widget> orderPills(Order o) => [
      Pill.status(o.status),
      if (o.status == 'approved' && stageLabel[o.deliveryStage] != null)
        Pill(stageLabel[o.deliveryStage]!, color: const Color(0xFF1E429F), bg: const Color(0xFFE1EFFE)),
      if (o.pay?.status == 'confirmed') const Pill('Payment confirmed', color: Color(0xFF03543F), bg: Color(0xFFDEF7EC)),
      if (o.status == 'approved' && (o.pay?.short ?? false)) const Pill('Short payment', color: Color(0xFFC2410C), bg: Color(0xFFFFEDD5)),
      if (o.pay?.status == 'rejected') const Pill('Payment rejected', color: Color(0xFF9B1C1C), bg: Color(0xFFFDE8E8)),
      if (o.ret?.status == 'pending') const Pill('Return requested', color: Color(0xFF92400E), bg: Color(0xFFFEF3C7)),
      if (o.ret?.status == 'approved') const Pill('Returned', color: Color(0xFF5521B5), bg: Color(0xFFEDEBFE)),
    ];
