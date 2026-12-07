import 'package:flutter_test/flutter_test.dart';
import 'package:portal/core/util/version.dart';

void main() {
  test('compareVersions', () {
    expect(compareVersions('1.0.0', '1.0.0'), 0);
    expect(compareVersions('1.0.0+5', '1.0.0'), 0);
    expect(compareVersions('1.2.10', '1.2.9'), 1);
    expect(compareVersions('1.0', '1.0.1'), -1);
    expect(compareVersions('2.0.0', '10.0.0'), -1);
  });
}
