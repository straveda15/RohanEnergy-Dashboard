/// Every failure the app shows to the user. [message] is user-facing: the server's own text when it sent one.
class ApiException implements Exception {
  const ApiException(this.message, {this.status = 0, this.code, this.fields = const {}, this.kind = ApiErrorKind.server});

  final String message;
  final int status;

  /// Token errors from app-auth.php: token_missing, token_invalid, token_expired, token_revoked, refresh_expired, session_missing.
  final String? code;

  /// 422 validation errors: field key -> message (keys such as sap_code, items, item_0, ...).
  final Map<String, String> fields;
  final ApiErrorKind kind;

  bool get isAuth => status == 401;

  static const networkMessage = 'Cannot reach the server. Check your internet connection and try again.';
  static const timeoutMessage = 'The server took too long to answer. Please try again.';

  @override
  String toString() => 'ApiException($status${code == null ? '' : ' $code'}): $message';
}

enum ApiErrorKind { network, timeout, server, auth }
