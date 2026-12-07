import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A tiny fake of the portal's PHP endpoints for unit / widget tests. Each handler gets the request and returns (status, json).
typedef FakeHandler = (int, Map<String, Object?>) Function(FakeRequest r);

class FakeRequest {
  FakeRequest(this.method, this.script, this.query, this.body, this.headers);
  final String method, script;
  final Map<String, dynamic> query;
  final Map<String, dynamic> body;
  final Map<String, dynamic> headers;
  String get action => '${query['action'] ?? body['action'] ?? ''}';
  String? get bearer {
    final h = headers['Authorization'] ?? headers['authorization'];
    return h is String && h.startsWith('Bearer ') ? h.substring(7) : null;
  }
}

class FakePortal implements HttpClientAdapter {
  FakePortal(this.handler);
  FakeHandler handler;
  final requests = <FakeRequest>[];
  bool offline = false;

  /// Extra Set-Cookie headers per script (sign-in).
  Map<String, List<String>> setCookies = {};

  int count(String action) => requests.where((r) => r.action == action).length;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (offline) throw DioException.connectionError(requestOptions: o, reason: 'offline');
    Map<String, dynamic> body = <String, dynamic>{};
    if (o.data is String && (o.data as String).isNotEmpty) body = jsonDecode(o.data as String) as Map<String, dynamic>;
    if (o.data is FormData) {   // an upload: its fields, plus the file's name and size
      final fd = o.data as FormData;
      body = {for (final f in fd.fields) f.key: f.value};
      for (final f in fd.files) {
        body['${f.key}_name'] = f.value.filename;
        body['${f.key}_size'] = f.value.length;
      }
    }
    final r = FakeRequest(o.method, o.path, o.queryParameters, body, o.headers);
    requests.add(r);
    final (status, json) = handler(r);
    return ResponseBody.fromString(jsonEncode(json), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
      if (setCookies[o.path] != null) 'set-cookie': setCookies[o.path]!,
    });
  }

  @override
  void close({bool force = false}) {}
}

const userRohan = {
  'username': 'rohan_c1', 'role': 'zone', 'label': 'Rohan Central 1', 'filter': {'zone': 'Central Zone'}, 'hidden_cols': [], 'hidden_pages': [],
  'org': 'rohan', 'ros': [], 'level': 'zone', 'sales_areas': [],
};
const pagesRohan = [
  {'id': 'dashboard', 'label': 'Dashboard'}, {'id': 'rawdata', 'label': 'Raw Data'}, {'id': 'neworder', 'label': 'New Order'},
  {'id': 'myorders', 'label': 'My Orders'}, {'id': 'approvals', 'label': 'Pending Approvals'}, {'id': 'returns', 'label': 'Returns'},
  {'id': 'sap', 'label': 'SAP Numbers'}, {'id': 'team', 'label': 'Regional Officers'}, {'id': 'roreport', 'label': 'RO Report'}, {'id': 'mis', 'label': 'MIS'},
];
Map<String, Object?> tokenJson(String n, {bool mustChange = false}) => {
      'ok': true, 'access_token': 'access$n', 'refresh_token': 'refresh$n', 'token_type': 'Bearer', 'expires_in': 3600,
      'refresh_expires_in': 2592000, 'csrf': 'csrf$n', 'user': userRohan, 'pages': pagesRohan, 'must_change_password': mustChange,
    };
