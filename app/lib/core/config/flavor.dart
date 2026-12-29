import 'dart:io' show Platform;

/// Build flavor, passed by `flutter run --flavor dev` (Flutter sets FLUTTER_APP_FLAVOR).
/// Never reimplement server logic here: this only says WHICH server to talk to.
enum Flavor { dev, staging, prod }

const _flavorName = String.fromEnvironment('FLUTTER_APP_FLAVOR');

Flavor get flavor => Flavor.values.firstWhere(
      (f) => f.name == _flavorName,
      orElse: () => Flavor.dev,
    );

/// Optional override: --dart-define=API_BASE=http://192.168.1.20:8100 (a real phone reaching the Mac).
const _apiBaseOverride = String.fromEnvironment('API_BASE');

/// Root of the portal (the folder that holds auth.php, orders.php, ...), always ending in '/'.
String get apiBase {
  final base = _apiBaseOverride.isNotEmpty ? _apiBaseOverride : _defaultBase();
  return base.endsWith('/') ? base : '$base/';
}

String _defaultBase() {
  switch (flavor) {
    case Flavor.dev:
      // Android emulator reaches the Mac at 10.0.2.2; the iOS simulator shares the Mac's localhost.
      return Platform.isAndroid ? 'http://10.0.2.2:8100' : 'http://localhost:8100';
    case Flavor.staging:
      return 'https://CHANGE-ME-staging.example.com';
    case Flavor.prod:
      return 'https://rohanenergy.com/HPCL-DEF-DASHBOARD';
  }
}

/// Dev builds also list the pages that later phases will build (as "coming soon" placeholders), so the menu can be checked
/// against the server. Staging and production show only the pages that are built.
bool get showPlannedPages => flavor == Flavor.dev;
