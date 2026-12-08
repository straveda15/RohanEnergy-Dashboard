import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

final usersRepositoryProvider = Provider<UsersRepository>((ref) => UsersRepository(ref.watch(apiClientProvider)));

/// auth.php for Users & Zones, Regional Officers and Outlet Profiles (Phase 9). The pages and forms come from the server as the web draws them
/// (users_view, user_form, outlet_view ...); accounts are made and changed with the web's own actions (add_user, update_user_access ...), so the
/// server decides who may manage whom.
class UsersRepository {
  UsersRepository(this.api);
  final ApiClient api;

  /// Users & Zones ([page] zones) or a Zone Officer's Regional Officers ([page] team).
  Future<J> view(String page, {String org = '', String zone = '', String q = ''}) async =>
      J(await api.get('auth.php', {'action': 'users_view', 'page': page, if (org.isNotEmpty) 'org': org, if (zone.isNotEmpty) 'zone': zone, if (q.isNotEmpty) 'q': q}));

  /// The add / edit form of a Zone Officer (zo), Regional Officer (ro) or Super Admin (sa); [username] = edit; [parent] = the Zone Officer chosen to start with.
  Future<J> form(String kind, {String username = '', String parent = ''}) async =>
      J(await api.get('auth.php', {'action': 'user_form', 'form': kind, if (username.isNotEmpty) 'username': username, if (parent.isNotEmpty) 'parent': parent}));

  /// One of the web's account actions (add_user, update_user_access, add_regional_officer, update_regional_officer, add_super_admin,
  /// update_super_admin, update_user_password, delete_user, convert_to_sales_areas), with the body the web sends.
  Future<J> act(String action, Map<String, Object?> body) async => J(await api.post('auth.php', {'action': action, ...body}));

  Future<J> officerRead(String name, List<int> bytes) async => J(await api.upload('auth.php', {'action': 'officer_read'}, name, bytes));

  /// The import's check ([dryRun]) or the import itself, for the sheets as the server read them (with the level chosen for each).
  Future<J> officerImport({required bool dryRun, required String org, required String areasBy, required List<Object?> sheets}) async =>
      J(await api.post('auth.php', {'action': 'officer_import', 'dry_run': dryRun, 'org': org, 'areas_by': areasBy, 'sheets': sheets}));

  Future<Download> officerLogins(Object? result, Object? sent) =>
      api.download('auth.php', {'action': 'officer_logins_xlsx'}, body: {'action': 'officer_logins_xlsx', 'result': result, 'sent': sent});

  Future<J> outletView({String q = '', String ro = '', String zo = '', int page = 1}) async =>
      J(await api.post('auth.php', {'action': 'outlet_view', 'q': q, 'ro': ro, 'zo': zo, 'page': page}));

  Future<J> outletHint(String sap) async => J(await api.post('auth.php', {'action': 'outlet_hint', 'sap_code': sap}));

  Future<J> outletRead(String name, List<int> bytes) async => J(await api.upload('auth.php', {'action': 'outlet_read'}, name, bytes));

  /// One slice of the outlet sheet (the rows outlet_read gave: sap, name, idx).
  Future<J> outletImport(List<Object?> rows, {required bool reset}) async => J(await api.post('auth.php', {'action': 'outlet_import', 'rows': rows, 'reset': reset}));

  Future<Download> outletLogins({String q = '', String ro = '', String zo = ''}) =>
      api.download('auth.php', {'action': 'outlet_logins_xlsx'}, body: {'action': 'outlet_logins_xlsx', 'q': q, 'ro': ro, 'zo': zo});
}

// ── the web's own steps in the browser (orders.js), on the server's form: what Save sends and the checks before it ─────────────────────────────

/// A tick-box of the zone / state picker.
class PickBox {
  PickBox(this.value, this.name, this.on);
  final String value, name;
  bool on;
}

/// A zone with its regions (or, for a Super Admin, its states).
class PickZone {
  PickZone(this.name, this.zone, this.boxes);
  final String name, zone;
  final List<PickBox> boxes;

  /// The head box: every box ticked (true), none (false), some (null = the web's "indeterminate").
  bool? get head {
    final n = boxes.where((b) => b.on).length;
    return n == boxes.length ? true : (n == 0 ? false : null);
  }

  static List<PickZone> of(List<J> zones) => [
    for (final z in zones) PickZone(z.s('name'), z.s('zone'), [for (final b in z.list('regions')) PickBox(b.s('value'), b.s('name'), b.b('on'))]),
  ];
}

/// orders.js zone picker / state picker: ticking a zone ticks all its boxes; a state listed under several zones is ONE state, its boxes kept in step.
void pickZone(List<PickZone> zones, PickZone z, bool on, {bool states = false}) {
  for (final b in z.boxes) {
    b.on = on;
  }
  if (states) {
    final vals = {for (final b in z.boxes) b.value};
    for (final x in zones) {
      for (final b in x.boxes) {
        if (vals.contains(b.value)) b.on = on;
      }
    }
  }
}

void pickBox(List<PickZone> zones, PickBox box, bool on, {bool states = false}) {
  box.on = on;
  if (states) {
    for (final x in zones) {
      for (final b in x.boxes) {
        if (b.value == box.value) b.on = on;
      }
    }
  }
}

/// zpBody: the zones that have a region ticked, and those regions when some are left out ([sendRos] 'always': every time, the HPCL Super Admin).
/// Null = nothing ticked.
Map<String, Object?>? zoneBody(List<PickZone> zones, String sendRos) {
  final on = zones.where((z) => z.boxes.any((b) => b.on)).toList();
  if (on.isEmpty) return null;
  final partial = on.any((z) => z.boxes.any((b) => !b.on));
  return {
    'sheet_zones': [for (final z in on) z.name],
    if (partial || sendRos == 'always') 'ros': [for (final z in on) for (final b in z.boxes) if (b.on) b.value],
  };
}

/// The states ticked (a state once), and whether every box is ticked (zpRos / zpAll).
({List<String> states, bool all}) statesPicked(List<PickZone> zones) {
  final seen = <String>{};
  final out = <String>[];
  var all = true;
  for (final z in zones) {
    for (final b in z.boxes) {
      if (!b.on) all = false;
      if (b.on && seen.add(b.value)) out.add(b.value);
    }
  }
  return (states: out, all: all);
}

/// Page access: the boxes as the server gave them, the unticked ones sent as hidden_pages.
class PageBox {
  PageBox(this.id, this.label, this.on);
  final String id, label;
  bool on;
  static List<PageBox>? of(J form) => form['pages'] == null ? null : [for (final p in form.list('pages')) PageBox(p.s('id'), p.s('label'), p.b('on'))];
}

/// pagesPicked: the unticked pages, or the web's message when none is ticked.
({List<String> hidden, String? error}) pagesPicked(List<PageBox> pages) =>
    pages.any((p) => p.on) ? (hidden: [for (final p in pages) if (!p.on) p.id], error: null) : (hidden: const [], error: 'Tick at least one page the user can see.');

/// The sales areas ticked, in the order of the region's list (pickedSAs).
List<String> salesAreasPicked(List<String> list, Set<String> on) => [for (final d in list) if (on.contains(d)) d];

final usernameRe = RegExp(r'^[A-Za-z0-9_]{1,40}$');
const usernameError = 'The username can only contain letters, numbers and underscores.';
const passwordShort = 'The password must be at least 8 characters.';
const fillIn = 'Fill in name, username and password.';

/// orders.js outUpload: the outlet sheet is sent in slices of 150 rows; the counts of every slice are added up.
const outletSlice = 150;

class OutletTotals {
  int created = 0, updated = 0, kept = 0, outside = 0, missingN = 0, failed = 0;
  final missing = <String>[];
  String error = '';

  void add(J j) {
    created += j.i('created');
    updated += j.i('updated');
    kept += j.i('kept');
    outside += j.i('outside');
    missingN += j.i('missing_n');
    for (final x in j.strings('missing')) {
      if (missing.length < 50) missing.add(x);
    }
  }
}
