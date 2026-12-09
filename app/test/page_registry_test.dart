import 'package:flutter_test/flutter_test.dart';
import 'package:portal/features/auth/data/models.dart';
import 'package:portal/features/shell/page_registry.dart';

void main() {
  final server = [
    for (final id in ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis']) AppPage(id: id, label: id),
  ];

  test('dev builds list every web page the server gives, built or planned, in the server\'s order', () {
    final ids = visiblePages(server, includePlanned: true).map((p) => p.id);
    expect(ids, ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis']);
  });

  test('staging / production: only built pages (Phase 10: + Dashboard, Raw Data, MIS)', () {
    expect(visiblePages(server, includePlanned: false).map((p) => p.id), ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis']);
  });

  test('a page the server does not give is never shown; an unknown page id is never shown', () {
    expect(visiblePages([const AppPage(id: 'mis', label: 'MIS')], includePlanned: true).map((p) => p.id), ['mis']);
    expect(visiblePages([const AppPage(id: 'something_new', label: 'X')], includePlanned: true), isEmpty);
  });
}
