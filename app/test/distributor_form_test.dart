import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/core/util/json.dart';
import 'package:portal/features/distributor/dist_misc.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

void main() {
  late FakePortal portal;

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'po_geo' => (200, {
            'ok': true,
            'zones': [
              {'zone': 'MP Zone', 'regions': [{'ro': 'BHOPAL RET RO', 'name': 'Bhopal'}]},
              {'zone': 'CG Zone', 'regions': [{'ro': 'BILASPUR RET RO', 'name': 'Bilaspur'}]},
            ],
            'sas': {
              'BHOPAL RET RO': {'BETUL RETAIL SA': 104, 'BHOPAL RETAIL SA': 71},
              'BILASPUR RET RO': {'KORBA RETAIL SA': 78},
            },
          }),
        _ => (200, {'ok': true, 'distributors': []}),
      };

  Future<void> pump(WidgetTester t, {J? existing}) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    await t.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
      ],
      child: MaterialApp(home: DistributorForm(existing: existing)),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('zone -> region -> sales areas: the count is that of the ticked sales areas, and they are what is sent', (t) async {
    await pump(t);
    await t.tap(find.text('MP Zone'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('df-region-BHOPAL RET RO')));
    await t.pumpAndSettle();
    expect(find.text('Will see 175 SAP numbers'), findsOneWidget);
    await t.tap(find.byKey(const Key('sa-BETUL RETAIL SA')));
    await t.pumpAndSettle();
    expect(find.text('Will see 71 SAP numbers'), findsOneWidget);
    await t.tap(find.byKey(const Key('df-save')));
    await t.pumpAndSettle();
    final body = portal.requests.singleWhere((r) => r.action == 'po_dist_save').body;
    expect(body['regions'], ['BHOPAL RET RO']);
    expect(body['sales_areas'], {'BHOPAL RET RO': ['BHOPAL RETAIL SA']});
    expect(body.containsKey('districts'), isFalse);
  });

  testWidgets('a Distributor saved with districts is asked to tick its sales areas', (t) async {
    await pump(t, existing: const J({'id': 4, 'label': 'Old', 'username': 'old', 'regions': ['BHOPAL RET RO'], 'districts': {'BHOPAL RET RO': ['BHOPAL']}, 'sales_areas': <String, Object?>{}, 'pages': ['dpo']}));
    expect(find.textContaining('was set up with districts'), findsOneWidget);
    expect(find.text('Will see 0 SAP numbers'), findsOneWidget);
  });
}
