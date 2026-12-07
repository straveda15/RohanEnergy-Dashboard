/// Read-only typed access to a JSON object from the server (display only: no rule of the portal is worked out from it).
class J {
  const J(this.m);
  factory J.of(Object? v) => J(v is Map<String, dynamic> ? v : (v is Map ? v.cast<String, dynamic>() : const {}));
  final Map<String, dynamic> m;

  Object? operator [](String k) => m[k];
  bool has(String k) => m[k] != null;
  String s(String k) {
    final v = m[k];
    if (v == null) return '';
    if (v is double && v == v.truncateToDouble()) return v.toInt().toString();
    return '$v';
  }

  String? sn(String k) => m[k] == null ? null : s(k);
  num n(String k) {
    final v = m[k];
    return v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  }

  num? nn(String k) {
    final v = m[k];
    return v is num ? v : (v == null ? null : num.tryParse('$v'));
  }

  int i(String k) => n(k).toInt();
  bool b(String k) => m[k] == true;
  List<J> list(String k) => [for (final x in (m[k] as List? ?? const [])) J.of(x)];
  List<String> strings(String k) => [for (final x in (m[k] as List? ?? const [])) '${x ?? ''}'];
  J obj(String k) => J.of(m[k]);
}
