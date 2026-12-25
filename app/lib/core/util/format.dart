import 'package:intl/intl.dart';

/// Display only (Indian digit grouping, as the web shows numbers). No arithmetic happens here.
final _int = NumberFormat('#,##,##0', 'en_IN');
final _money = NumberFormat('#,##,##0.00', 'en_IN');

String fmtN(num n) => _int.format(n);
String fmtMoney(num n) => '₹${_money.format(n)}';

/// The web's `rs`: rupees with Indian grouping, no decimals when whole (₹1,65,200 or ₹1,65,200.50). Display only.
String rupees(num? n) {
  if (n == null) return '—';
  final whole = n == n.roundToDouble();
  return '₹${NumberFormat(whole ? '#,##,##0' : '#,##,##0.00', 'en_IN').format(n)}';
}

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-12-02" -> "2 Dec 2026" (as the web).
String fmtDate(String? d) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(d ?? '');
  return m == null ? (d ?? '—') : '${int.parse(m.group(3)!)} ${_mon[int.parse(m.group(2)!) - 1]} ${m.group(1)}';
}

/// "2026-12-02 14:05:00" -> "2 Dec 2026, 14:05" (the web's fmtDT).
String fmtDateTime(String? d) {
  if ((d ?? '').isEmpty) return '—';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})').firstMatch(d!);
  return m == null ? d : '${int.parse(m.group(3)!)} ${_mon[int.parse(m.group(2)!) - 1]} ${m.group(1)}, ${m.group(4)}:${m.group(5)}';
}

/// "2026-12-02" -> "2 Dec" (the web's fmtDS).
String fmtDayMonth(String? d) {
  if ((d ?? '').isEmpty) return '—';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(d!);
  return m == null ? d : '${int.parse(m.group(3)!)} ${_mon[int.parse(m.group(2)!) - 1]}';
}
