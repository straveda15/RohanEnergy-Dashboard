import 'package:flutter_test/flutter_test.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/network/api_exception.dart';
import 'package:portal/core/storage/token_store.dart';

import 'support/fake_portal.dart';

void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  late ApiClient api;

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'access1', refresh: 'refresh1', csrf: 'csrf1'));
    portal = FakePortal((r) => (200, {'ok': true}));
    api = ApiClient(baseUrl: 'http://test/', store: store, adapter: portal);
  });

  test('sends the bearer token, and the csrf on POST', () async {
    await api.get('orders.php', {'action': 'meta'});
    await api.post('orders.php', {'action': 'delete', 'id': 1});
    expect(portal.requests[0].bearer, 'access1');
    expect(portal.requests[1].body['csrf'], 'csrf1');
    expect(portal.requests[1].query['action'], 'delete');
  });

  test('expired access token: refreshes once, retries, keeps the new tokens', () async {
    portal.handler = (r) {
      if (r.action == 'token_refresh') return (200, tokenJson('2'));
      if (r.bearer == 'access1') return (401, {'ok': false, 'error': 'Your session has expired.', 'code': 'token_expired'});
      return (200, {'ok': true, 'who': r.bearer, 'csrf': r.body['csrf']});
    };
    final j = await api.post('orders.php', {'action': 'save'});
    expect(j['who'], 'access2');
    expect(j['csrf'], 'csrf2', reason: 'the retried POST carries the new csrf');
    expect(store.tokens!.access, 'access2');
    expect(portal.requests.firstWhere((r) => r.action == 'token_refresh').body['refresh_token'], 'refresh1');
  });

  test('calls running at the same time share one refresh', () async {
    portal.handler = (r) {
      if (r.action == 'token_refresh') return (200, tokenJson('2'));
      if (r.bearer == 'access1') return (401, {'ok': false, 'error': 'x', 'code': 'token_expired'});
      return (200, {'ok': true});
    };
    await Future.wait([for (var i = 0; i < 5; i++) api.get('orders.php', {'action': 'meta'})]);
    expect(portal.count('token_refresh'), 1);
  });

  test('refresh refused: tokens deleted, signedOut fires, call fails with 401', () async {
    portal.handler = (r) {
      if (r.action == 'token_refresh') return (401, {'ok': false, 'error': 'Your session has expired. Please sign in again.', 'code': 'refresh_expired'});
      return (401, {'ok': false, 'error': 'Your session has expired.', 'code': 'token_expired'});
    };
    final reasons = <String>[];
    api.signedOut.listen(reasons.add);
    await expectLater(api.get('orders.php', {'action': 'meta'}), throwsA(isA<ApiException>().having((e) => e.isAuth, 'isAuth', true)));
    expect(store.tokens, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(reasons, hasLength(1));
  });

  test('revoked token (password changed elsewhere): signed out with the server message, no refresh', () async {
    portal.handler = (r) => (401, {'ok': false, 'error': 'Your password was changed. Please sign in again.', 'code': 'token_revoked'});
    await expectLater(api.get('orders.php', {'action': 'meta'}),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Your password was changed. Please sign in again.')));
    expect(portal.count('token_refresh'), 0);
    expect(store.tokens, isNull);
  });

  test('422 validation: message and fields from the server', () async {
    portal.handler = (r) => (422, {'ok': false, 'error': 'Please fix the highlighted fields.', 'fields': {'sap_code': 'Unknown SAP number.'}});
    await expectLater(
        api.post('orders.php', {'action': 'save'}),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 422)
            .having((e) => e.fields['sap_code'], 'field', 'Unknown SAP number.')));
  });

  test('change_password style answer: HTTP 200 with ok:false is a failure', () async {
    portal.handler = (r) => (200, {'ok': false, 'error': 'Your current password is not correct.'});
    await expectLater(api.post('auth.php', {'action': 'change_password'}),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Your current password is not correct.')));
  });

  test('server error without JSON, and no network', () async {
    portal.handler = (r) => (500, {});
    await expectLater(api.get('orders.php'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('HTTP 500'))));
    portal.offline = true;
    await expectLater(api.get('orders.php'),
        throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network).having((e) => e.message, 'm', ApiException.networkMessage)));
    expect(store.tokens, isNotNull, reason: 'being offline does not sign the user out');
  });

  test('a dropped connection: a read is sent again, something that changes data is not', () async {
    var drops = 1;
    portal.handler = (r) {
      if (drops > 0) {
        drops--;
        throw StateError('connection closed'); // dio reports it as a failed connection
      }
      return (200, {'ok': true});
    };
    expect((await api.get('orders.php', {'action': 'meta'}))['ok'], true);
    expect(portal.requests, hasLength(2));

    drops = 1;
    portal.requests.clear();
    await expectLater(api.post('orders.php', {'action': 'save'}), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network)));
    expect(portal.requests, hasLength(1));
  });

  test('api.php success without ok is a success', () async {
    portal.handler = (r) => (200, {'zones': {}});
    expect(await api.get('api.php', {'action': 'ref_lists'}), {'zones': {}});
  });

  test('PHPSESSID: the last one set wins (auth.php regenerates it)', () {
    const r = ApiResponse(200, {}, ['PHPSESSID=old; path=/', 'PHPSESSID=new; path=/; HttpOnly']);
    expect(r.phpSession, 'new');
  });
}
