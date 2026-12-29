import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../storage/token_store.dart';
import 'api_exception.dart';

/// Talks to the portal's PHP endpoints (auth.php, orders.php, app.php, ...).
///
/// - Signed-in calls carry `Authorization: Bearer <access token>`; POST bodies also get the `csrf` of the sign-in.
/// - An expired access token (401 `token_expired`) is refreshed once and the call retried. Calls running at the same time share that one refresh.
/// - Any other 401 ends the session: the tokens are deleted and [signedOut] fires, so the app returns to the sign-in screen.
/// - The portal's error format `{ok: false, error, fields?, code?}` becomes an [ApiException] with the server's own message.
class ApiClient {
  ApiClient({required String baseUrl, required this.store, HttpClientAdapter? adapter, Duration timeout = const Duration(seconds: 20)})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          responseType: ResponseType.plain, // decoded here: some error pages are not JSON
          validateStatus: (_) => true, // every status is handled below
        )) {
    // The server closes a connection that has been idle for a few seconds. Kept longer (Dart's default is 15 s), the next page could
    // be sent down a dead one and fail with "cannot reach the server" though the phone is online.
    _dio.httpClientAdapter = adapter ?? IOHttpClientAdapter(createHttpClient: () => HttpClient()..idleTimeout = const Duration(seconds: 3));
  }

  final Dio _dio;
  final TokenStore store;
  final _signedOut = StreamController<String>.broadcast();
  Future<Tokens?>? _refreshing;

  /// Fires with a user-facing reason when the server ends the session (expired, revoked, password changed, account removed).
  Stream<String> get signedOut => _signedOut.stream;

  /// Signed-in GET.
  Future<Map<String, dynamic>> get(String script, [Map<String, Object?> query = const {}]) =>
      _authed('GET', script, query: query);

  /// Signed-in POST (JSON). The `action` goes in the query string and the body, like the web portal does.
  Future<Map<String, dynamic>> post(String script, Map<String, Object?> body) =>
      _authed('POST', script, query: {if (body['action'] != null) 'action': body['action']}, body: body);

  /// A call without the bearer token (sign-in, token refresh, app version). [cookie]: a PHP session cookie to send.
  Future<ApiResponse> raw(String method, String script, {Map<String, Object?> query = const {}, Map<String, Object?>? body, String? cookie}) async {
    final res = await _request(method, script, query: query, body: body, headers: {'Cookie': ?cookie});
    return ApiResponse(res.statusCode ?? 0, _decode(res), res.headers.map['set-cookie'] ?? const []);
  }

  Future<Map<String, dynamic>> _authed(String method, String script, {Map<String, Object?> query = const {}, Map<String, Object?>? body}) async {
    final res = await _withToken((t) => _request(method, script,
        query: query, body: body == null ? null : {...body, 'csrf': t.csrf}, headers: {'Authorization': 'Bearer ${t.access}'}));
    return _envelope(_decode(res), res.statusCode ?? 0);
  }

  /// Uploads one file (multipart, as the web: the fields + "file"). The form is built again for the retry after a token refresh.
  Future<Map<String, dynamic>> upload(String script, Map<String, String> fields, String filename, List<int> bytes,
      {void Function(int sent, int total)? onProgress}) async {
    final res = await _withToken((t) => _send(() => _dio.post<dynamic>(
          script,
          queryParameters: {if (fields['action'] != null) 'action': fields['action']},
          data: FormData.fromMap({...fields, 'csrf': t.csrf, 'file': MultipartFile.fromBytes(bytes, filename: filename)}),
          options: Options(headers: {'Authorization': 'Bearer ${t.access}'}, sendTimeout: const Duration(minutes: 3), receiveTimeout: const Duration(minutes: 3)),
          onSendProgress: onProgress,
        )));
    return _envelope(_decode(res), res.statusCode ?? 0);
  }

  /// Downloads a file (orders.php file_download): the bytes, the file name the server gave and its type. Errors come as the usual JSON.
  /// With [body] it is a POST of that JSON (a file made from what is on the screen, e.g. the FOC page's sheet format).
  Future<Download> download(String script, Map<String, Object?> query, {Map<String, Object?>? body}) async {
    final res = await _withToken((t) => _send(safe: body == null, () => _dio.request<dynamic>(
          script,
          queryParameters: query,
          data: body == null ? null : jsonEncode({...body, 'csrf': t.csrf}),
          options: Options(
            method: body == null ? 'GET' : 'POST',
            headers: {'Authorization': 'Bearer ${t.access}', if (body != null) 'Content-Type': 'application/json'},
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(minutes: 3),
          ),
        )));
    final status = res.statusCode ?? 0;
    final type = res.headers.value('content-type') ?? '';
    final bytes = res.data is List<int> ? res.data as List<int> : const <int>[];
    if (status != 200 || type.contains('application/json')) {
      Map<String, dynamic> j = const {};
      try {
        final d = jsonDecode(utf8.decode(bytes));
        if (d is Map<String, dynamic>) j = d;
      } catch (_) {}
      _envelope(j.isEmpty ? {'ok': false} : j, status == 200 ? 500 : status);
    }
    final cd = res.headers.value('content-disposition') ?? '';
    final name = RegExp(r'filename="([^"]+)"').firstMatch(cd)?.group(1) ?? 'file';
    return Download(name, type.split(';').first.trim(), bytes);
  }

  /// Sends with the stored token; on 401 "token_expired" refreshes once and sends again; any other 401 ends the session.
  Future<Response<dynamic>> _withToken(Future<Response<dynamic>> Function(Tokens t) send) async {
    final stored = await store.read();
    if (stored == null) {
      throw const ApiException('Please sign in.', status: 401, code: 'token_missing', kind: ApiErrorKind.auth);
    }
    var tokens = stored;
    for (var attempt = 0;; attempt++) {
      final res = await send(tokens);
      final status = res.statusCode ?? 0;
      if (status != 401) return res;
      final json = _decodeAny(res.data);
      final code = json['code'] as String?;
      if (code == 'token_expired' && attempt == 0) {
        final fresh = await _refresh(tokens);
        if (fresh != null) {
          tokens = fresh;
          continue;
        }
      }
      await _endSession(_message(json, status, 'Your session has expired. Please sign in again.'));
      throw ApiException(_message(json, status, 'Your session has expired. Please sign in again.'),
          status: 401, code: code ?? 'token_revoked', kind: ApiErrorKind.auth);
    }
  }

  /// One refresh at a time. If another call already refreshed while this one waited, its new tokens are used.
  Future<Tokens?> _refresh(Tokens used) async {
    final current = await store.read();
    if (current != null && current.access != used.access) return current;
    final running = _refreshing;
    if (running != null) return running;
    final f = _doRefresh(used);
    _refreshing = f;
    try {
      return await f;
    } finally {
      _refreshing = null;
    }
  }

  Future<Tokens?> _doRefresh(Tokens used) async {
    final r = await raw('POST', 'app.php', query: {'action': 'token_refresh'}, body: {'action': 'token_refresh', 'refresh_token': used.refresh});
    if (r.status == 200 && r.json['ok'] == true) {
      final t = Tokens(access: '${r.json['access_token']}', refresh: '${r.json['refresh_token']}', csrf: '${r.json['csrf']}');
      await store.write(t);
      return t;
    }
    if (r.status == 401) return null; // refresh token expired / revoked: the caller ends the session
    throw ApiException(_message(r.json, r.status, 'The server had a problem (HTTP ${r.status}). Please try again in a moment.'), status: r.status);
  }

  Future<void> _endSession(String reason) async {
    await store.clear();
    _signedOut.add(reason);
  }

  Future<Response<dynamic>> _request(String method, String script,
          {Map<String, Object?> query = const {}, Map<String, Object?>? body, Map<String, String> headers = const {}}) =>
      _send(safe: method == 'GET', () => _dio.request<dynamic>(
            script,
            queryParameters: query.isEmpty ? null : query,
            data: body == null ? null : jsonEncode(body),
            options: Options(method: method, headers: {...headers, if (body != null) 'Content-Type': 'application/json'}),
          ));

  /// Turns a dropped connection or a timeout into the app's messages. [safe] (a read): tried once more before giving up.
  Future<Response<dynamic>> _send(Future<Response<dynamic>> Function() f, {bool safe = false}) async {
    try {
      return await f();
    } on DioException catch (e) {
      if (safe && (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.unknown)) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        return _send(f);
      }
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          throw const ApiException(ApiException.timeoutMessage, kind: ApiErrorKind.timeout);
        default:
          throw const ApiException(ApiException.networkMessage, kind: ApiErrorKind.network);
      }
    }
  }

  static Map<String, dynamic> _decodeAny(Object? data) {
    if (data is List<int>) {
      try {
        final j = jsonDecode(utf8.decode(data));
        return j is Map<String, dynamic> ? j : const {};
      } catch (_) {
        return const {};
      }
    }
    if (data is Map<String, dynamic>) return data;
    if (data is String && data.isNotEmpty) {
      try {
        final j = jsonDecode(data);
        return j is Map<String, dynamic> ? j : const {};
      } catch (_) {}
    }
    return const {};
  }

  static Map<String, dynamic> _decode(Response<dynamic> res) => _decodeAny(res.data);

  static String _message(Map<String, dynamic> json, int status, String fallback) {
    final e = json['error'];
    return e is String && e.trim().isNotEmpty ? e : fallback;
  }

  /// The portal's success / error envelope. Success: 2xx and `ok: true` (api.php answers without `ok`, so no `error` also counts).
  static Map<String, dynamic> _envelope(Map<String, dynamic> json, int status) {
    final ok = json['ok'];
    if (status >= 200 && status < 300 && json.isNotEmpty && (ok == true || (ok == null && json['error'] == null))) return json;
    final fields = <String, String>{};
    final f = json['fields'];
    if (f is Map) {
      for (final e in f.entries) {
        fields['${e.key}'] = '${e.value}';
      }
    }
    throw ApiException(
      _message(json, status, status >= 500 || json.isEmpty
          ? 'The server had a problem (HTTP $status). Please try again in a moment.'
          : 'Something went wrong. Please try again.'),
      status: status,
      code: json['code'] as String?,
      fields: fields,
    );
  }

  /// Turns a raw response into the envelope result (for callers of [raw]).
  static Map<String, dynamic> envelope(ApiResponse r) => _envelope(r.json, r.status);

  void dispose() {
    _signedOut.close();
    _dio.close(force: true);
  }
}

/// A downloaded file.
class Download {
  const Download(this.name, this.mime, this.bytes);
  final String name;
  final String mime;
  final List<int> bytes;
}

class ApiResponse {
  const ApiResponse(this.status, this.json, this.setCookies);
  final int status;
  final Map<String, dynamic> json;
  final List<String> setCookies;

  /// The last PHPSESSID the server set (auth.php regenerates the id at sign-in, so there can be two).
  String? get phpSession {
    String? v;
    for (final c in setCookies) {
      final m = RegExp(r'PHPSESSID=([^;]+)').firstMatch(c);
      if (m != null) v = m.group(1);
    }
    return v;
  }
}
