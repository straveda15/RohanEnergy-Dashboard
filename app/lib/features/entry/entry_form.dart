import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import 'entry_data.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);
const _ok = Color(0xFF0E9F6E);
const _bad = Color(0xFFE02424);

/// A number as JavaScript writes it (250, 12.5)
String jsNum(num n) => n is double && n == n.truncateToDouble() && n.abs() < 1e15 ? '${n.toInt()}' : '$n';

/// The "Submit new entry" form of the Data Entry tab ([admin] false) and the "Add single entry" form of the Admin tab ([admin] true), with the
/// web's behaviour: the date is today (only the Rohan Energy Super Admin may pick another), a state fills its zone and its regional offices,
/// an RO code fills the outlet's details (ro_lookup), EA x 20 fills the litres. [form] = entry_form's answer.
class EntryFormController extends ChangeNotifier {
  EntryFormController({required this.admin, required J form, String Function()? today}) : todayOf = today ?? (() => localToday()) {
    setForm(form);
    date = todayOf();
    item = items.isNotEmpty ? items.first : '';
  }

  final bool admin;

  /// today's date (the device's; a fixed day in tests)
  final String Function() todayOf;
  late J _f;
  late List<String> states, zones, ros, items;
  List<String> outlets = const [], districts = const [], salesAreas = const [], roCodes = const [];
  final outlet = TextEditingController(), roCode = TextEditingController(), district = TextEditingController(), salesArea = TextEditingController();
  final ea = TextEditingController(), vol = TextEditingController();
  String date = '', state = '', zone = '', ro = '', item = '';
  String status = '';
  Color statusColor = _faint;

  /// new lists from the server (the chosen values stay when they are still offered, as fillAdminForm keeps them)
  void setForm(J form) {
    _f = form;
    final f = form.obj('form');
    states = f.strings('states');
    zones = f.strings('zones');
    items = f.strings('items');
    ros = admin && state.isNotEmpty && _stateRo.containsKey(state) ? _stateRo[state]! : f.strings('ros');
    final l = form.obj('lists');
    outlets = l.strings('outlets');
    districts = l.strings('districts');
    salesAreas = l.strings('sales_areas');
    roCodes = l.strings('ro_codes');
    notifyListeners();
  }

  Map<String, List<String>> get _stateRo => {for (final e in _f.obj('form').obj('state_ro').m.entries) e.key: [for (final x in e.value as List) '$x']};
  String? _stateZone(String s) {
    final z = _f.obj('form').obj('state_zone').m[s];
    return z == null || '$z'.isEmpty ? null : '$z';
  }

  bool get dateFree => _f.b('today_free');

  /// a select's value: an option, or nothing chosen
  String _opt(List<String> opts, String v) => opts.contains(v) ? v : '';

  /// entrySyncZone (Data Entry) / syncZoneFromState (Admin)
  void setState_(String st) {
    state = st;
    if (admin) {
      zone = st.isNotEmpty ? _opt(zones, _stateZone(st) ?? '') : '';
      ros = st.isNotEmpty ? (_stateRo[st] ?? const []) : _f.obj('form').strings('all_ros');
    } else {
      if (st.isNotEmpty) zone = _opt(zones, _stateZone(st) ?? '');
      ros = _stateRo[st] ?? const [];
    }
    ro = '';
    notifyListeners();
  }

  void set({String? zone, String? ro, String? item, String? date}) {
    if (zone != null) this.zone = zone;
    if (ro != null) this.ro = ro;
    if (item != null) this.item = item;
    if (date != null) this.date = date;
    notifyListeners();
  }

  /// autoVol / entryAutoVol: litres = EA x 20
  void autoVol() {
    final n = orZero(admin ? jsParseFloat(ea.text) : jsParseInt(ea.text));
    vol.text = n != 0 ? jsNum(n * 20) : '';
  }

  /// roCodeTypeahead: the hint while a code is typed
  void typing() {
    final t = roCode.text.length >= 3 ? 'Type or select, then tab out to auto-fill' : '';
    if (t != status || statusColor != _faint) {
      status = t;
      statusColor = _faint;
      notifyListeners();
    }
  }

  void _status(String t, Color c) {
    status = t;
    statusColor = c;
    notifyListeners();
  }

  /// lookupRO / entryLookupRO: the RO reference fills outlet, district, sales area, state (-> zone, regions), zone and regional office
  Future<void> lookup(EntryRepository repo) async {
    final code = roCode.text.trim();
    if (code.isEmpty) return _status('', _faint);
    _status('Looking up...', _faint);
    J j;
    try {
      j = await repo.lookup(code);
    } on ApiException catch (e) {
      return _status(e.status >= 500 || e.status == 0 ? 'Lookup failed: ${e.message}' : 'Error: ${e.message}', _bad);
    } catch (e) {
      return _status('Lookup failed: $e', _bad);
    }
    if (!j.b('found')) return _status(admin ? 'RO code not found in reference sheet' : 'RO code not found', _bad);
    if (j.s('outlet').isNotEmpty) outlet.text = j.s('outlet');
    if (j.s('district').isNotEmpty) district.text = j.s('district');
    if (j.s('salesArea').isNotEmpty) salesArea.text = j.s('salesArea');
    if (j.s('state').isNotEmpty) {
      final st = j.s('state');
      if (admin && !states.contains(st)) states = [...states, st];
      if (states.contains(st)) setState_(st);
    }
    if (j.s('zone').isNotEmpty) {
      final z = j.s('zone');
      if (admin && !zones.contains(z)) zones = [...zones, z];
      if (zones.contains(z)) zone = z;
    }
    if (j.s('ro').isNotEmpty) {
      final r = j.s('ro');
      if (!ros.contains(r)) ros = [...ros, r];
      ro = r;
    }
    _status('Auto-filled from RO reference', _ok);
  }

  /// readEntryForm / readAdminForm: the entry, or null and the message
  (Entry?, String?) read() {
    final o = outlet.text.trim();
    final e = orZero(admin ? jsParseFloat(ea.text) : jsParseInt(ea.text));
    final v = orZero(admin ? jsParseFloat(vol.text) : jsParseInt(vol.text));
    if (date.isEmpty || o.isEmpty || state.isEmpty || ro.isEmpty || zone.isEmpty || v == 0) {
      return (null, admin ? 'Fill all required fields (date, outlet, state, RO, zone and volume)' : 'Fill all required fields');
    }
    return (
      {
        'date': date,
        if (admin) 'month': date.substring(0, 7),
        if (admin) 'day': orZero(jsParseInt(date.split('-').elementAtOrNull(2))),
        'outlet': o, 'roCode': roCode.text.trim(), 'district': district.text.trim(), 'state': state, 'salesArea': salesArea.text.trim(),
        'ro': ro, 'zone': zone, 'item': item, 'ea': e, 'vol': v,
      },
      null
    );
  }

  /// clearEntryForm / clearAdminForm: outlet, code, district, sales area, EA and litres emptied; the date back to today; state, zone, RO, item stay
  void clear() {
    for (final c in [outlet, roCode, district, salesArea, ea, vol]) {
      c.clear();
    }
    date = todayOf();
    status = '';
    notifyListeners();
  }

  /// saveEntryTemplate: the outlet's details (null + message when there is no outlet name)
  Map<String, Object?>? template() {
    final o = outlet.text.trim();
    if (o.isEmpty) return null;
    final d = district.text.trim();
    return {'name': o + (d.isNotEmpty ? ' — $d' : ''), 'outlet': o, 'roCode': roCode.text.trim(), 'district': d, 'state': state, 'salesArea': salesArea.text.trim(),
      'ro': ro, 'zone': zone, 'item': item};
  }

  /// loadEntryTemplate: the boxes take the template's values (a value the box does not offer leaves it empty, as a browser's select does)
  void loadTemplate(Map<String, Object?> t) {
    String s(String k) => '${t[k] ?? ''}';
    outlet.text = s('outlet');
    roCode.text = s('roCode');
    district.text = s('district');
    salesArea.text = s('salesArea');
    state = _opt(states, s('state'));
    ro = _opt(ros, s('ro'));
    zone = _opt(zones, s('zone'));
    final it = s('item').isEmpty ? 'HP DEF - 1X20L' : s('item');
    item = _opt(items, it);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final c in [outlet, roCode, district, salesArea, ea, vol]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// The form's boxes (index.html: Date, Outlet Name, RO Code, District, State, Sales Area, Regional Office, Zone, Item, Volume EA, Volume (Litres)).
class EntryFields extends StatefulWidget {
  const EntryFields({super.key, required this.c, required this.repo, required this.prefix});
  final EntryFormController c;
  final EntryRepository repo;

  /// 'e' (Data Entry) or 'a' (Admin): the keys of the boxes, as the web's ids (e-date, a-outlet...)
  final String prefix;

  @override
  State<EntryFields> createState() => _EntryFieldsState();
}

class _EntryFieldsState extends State<EntryFields> {
  final _codeFocus = FocusNode();
  final _focus = <String, FocusNode>{};
  String _codeAtFocus = '';

  EntryFormController get c => widget.c;
  String get p => widget.prefix;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
    _codeFocus.addListener(() {
      if (_codeFocus.hasFocus) {
        _codeAtFocus = c.roCode.text;
      } else if (c.roCode.text != _codeAtFocus) {
        _codeAtFocus = c.roCode.text;
        c.lookup(widget.repo);   // onchange: the box was left with a new code
      }
    });
  }

  void _changed() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    c.removeListener(_changed);
    _codeFocus.dispose();
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.parse(c.todayOf());
    final cur = DateTime.tryParse(c.date) ?? today;
    final d = await showDatePicker(context: context, initialDate: cur.isAfter(today) ? today : cur, firstDate: DateTime(2020), lastDate: today);
    if (d != null) c.set(date: localToday(d));
  }

  InputDecoration _dec(String label, {String? hint}) =>
      InputDecoration(labelText: label, hintText: hint, isDense: true, border: const OutlineInputBorder(), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10));

  Widget _drop(String key, String label, String value, String? first, List<String> opts, void Function(String) on) => KeyedSubtree(
      // a new box when the value or the choices change from outside (a state picked, a lookup, a template)
      key: ValueKey('$key|$value|${opts.join('|')}'),
      child: DropdownButtonFormField<String>(
        key: Key('$p-$key'),
        initialValue: opts.contains(value) || (first != null && value.isEmpty) ? value : (first != null ? '' : opts.firstOrNull),
        isExpanded: true,
        decoration: _dec(label),
        items: [
          if (first != null) DropdownMenuItem(value: '', child: Text(first, style: const TextStyle(fontSize: 14, color: _muted))),
          for (final o in opts.toSet()) DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14))),
        ],
        onChanged: (v) => on(v ?? ''),
      ));

  /// a text box with the suggestions of a datalist
  Widget _suggest(String key, String label, TextEditingController ctl, List<String> opts, {String? hint, FocusNode? focus, void Function(String)? onPick, void Function(String)? onChanged}) {
    final fn = focus ?? _focus.putIfAbsent(key, FocusNode.new);
    return RawAutocomplete<String>(
      textEditingController: ctl,
      focusNode: fn,
      optionsBuilder: (v) {
        final q = v.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<String>.empty();
        return opts.where((o) => o.toLowerCase().contains(q) && o != v.text).take(30);
      },
      onSelected: (v) => onPick?.call(v),
      fieldViewBuilder: (ctx, t, f, submit) => TextField(
        key: Key('$p-$key'),
        controller: t,
        focusNode: f,
        decoration: _dec(label, hint: hint),
        textInputAction: TextInputAction.next,
        onChanged: onChanged,
        onSubmitted: (_) => submit(),
      ),
      optionsViewBuilder: (ctx, select, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
            child: ListView(padding: EdgeInsets.zero, shrinkWrap: true, children: [
              for (final o in options) ListTile(dense: true, title: Text(o, style: const TextStyle(fontSize: 13)), onTap: () => select(o)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 10, width: 10);
    Widget two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), gap, Expanded(child: b)]);
    final free = c.dateFree;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        key: Key('$p-date'),
        onTap: free ? _pickDate : null,
        child: InputDecorator(
          decoration: _dec('Date').copyWith(
            filled: !free,
            fillColor: const Color(0xFFF3F4F6),
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            helperText: free ? 'Today by default - you can choose another date' : 'Entries are dated today; only the Super Admin can change the date',
            helperMaxLines: 2,
          ),
          child: Text(c.date, key: Key('$p-date-text')),
        ),
      ),
      gap,
      _suggest('outlet', 'Outlet Name', c.outlet, c.outlets, hint: 'Outlet name'),
      gap,
      _suggest('rocode', 'RO Code', c.roCode, c.roCodes, hint: '41086400', focus: _codeFocus, onChanged: (_) => c.typing(), onPick: (_) {
        _codeAtFocus = c.roCode.text;
        c.lookup(widget.repo);
      }),
      if (c.status.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 3, left: 2), child: Text(c.status, key: Key('$p-ro-lookup-status'), style: TextStyle(fontSize: 11.5, color: c.statusColor))),
      gap,
      _suggest('district', 'District', c.district, c.districts, hint: 'District'),
      gap,
      _drop('state', 'State', c.state, 'Select state', c.states, c.setState_),
      gap,
      _suggest('salesarea', 'Sales Area', c.salesArea, c.salesAreas, hint: 'Sales area'),
      gap,
      _drop('ro', 'Regional Office', c.ro, 'Select RO', c.ros, (v) => c.set(ro: v)),
      gap,
      _drop('zone', 'Zone', c.zone, 'Select zone', c.zones, (v) => c.set(zone: v)),
      gap,
      _drop('item', 'Item', c.item, null, c.items, (v) => c.set(item: v)),
      gap,
      two(
        TextField(key: Key('$p-ea'), controller: c.ea, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _dec('Volume EA', hint: '50'), onChanged: (_) => c.autoVol()),
        TextField(key: Key('$p-vol'), controller: c.vol, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _dec('Volume (Litres)', hint: '1000')),
      ),
    ]);
  }
}

/// The queued entries (renderEntryQueue / renderAdminQueue): one line per entry with its fields, an edit button (Data Entry) and remove.
class QueueList extends StatelessWidget {
  const QueueList({super.key, required this.rows, required this.prefix, required this.onRemove, this.onEdit});
  final List<Entry> rows;
  final String prefix;
  final void Function(int i) onRemove;
  final void Function(int i)? onEdit;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, d) in rows.indexed)
          Container(
            key: Key('$prefix-queue-$i'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${d['outlet']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('${d['date']} · ${d['district']} · ${d['state']} · ${d['ro']} · ${d['zone']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                  Text('${d['item']} · ${d['ea']} EA · ${fmtIN(d['vol'] as num? ?? 0)} L', style: const TextStyle(fontSize: 11.5, color: _muted)),
                ]),
              ),
              if (onEdit != null) IconButton(key: Key('$prefix-queue-edit-$i'), tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => onEdit!(i)),
              IconButton(key: Key('$prefix-queue-remove-$i'), tooltip: 'Remove', icon: const Icon(Icons.close, size: 20, color: _bad), onPressed: () => onRemove(i)),
            ]),
          ),
      ]);
}

/// One value of a dropdown in an editor: the choices, with the entry's own value added when it is not one of them.
List<String> withCur(List<String> opts, Object? v) => v != null && '$v'.isNotEmpty && !opts.contains('$v') ? [...opts, '$v'] : opts;

/// A small editor sheet: text boxes and dropdowns for some fields of an entry (the web's inline edit rows). Returns the values typed, or null.
Future<Map<String, String>?> editSheet(BuildContext context, {required String title, required List<EditField> fields, String button = 'Save'}) =>
    showModalBottomSheet<Map<String, String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _EditSheet(title: title, fields: fields, button: button),
    );

class EditField {
  const EditField(this.key, this.label, this.value, {this.options, this.number = false, this.date = false});
  final String key, label, value;

  /// a dropdown with these choices (null = a text box)
  final List<String>? options;
  final bool number, date;
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.title, required this.fields, required this.button});
  final String title, button;
  final List<EditField> fields;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _t = {for (final f in widget.fields) if (f.options == null) f.key: TextEditingController(text: f.value)};
  late final _v = {for (final f in widget.fields) if (f.options != null) f.key: f.value};

  @override
  void dispose() {
    for (final c in _t.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  // the title and the buttons stay at the top; the fields scroll under them (all built: a sheet holds twenty at most)
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('edit-save'),
                onPressed: () => Navigator.pop(context, {for (final e in _t.entries) e.key: e.value.text, ..._v}),
                child: Text(widget.button),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _fields()),
            ),
          ),
        ]),
      );

  List<Widget> _fields() => [
          for (final f in widget.fields) ...[
            if (f.options != null)
              DropdownButtonFormField<String>(
                key: Key('edit-${f.key}'),
                initialValue: f.options!.contains(_v[f.key]) ? _v[f.key] : f.options!.firstOrNull,
                isExpanded: true,
                decoration: InputDecoration(labelText: f.label, isDense: true, border: const OutlineInputBorder()),
                items: [for (final o in f.options!.toSet()) DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)))],
                onChanged: (v) => _v[f.key] = v ?? '',
              )
            else
              TextField(
                key: Key('edit-${f.key}'),
                controller: _t[f.key],
                keyboardType: f.number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
                decoration: InputDecoration(labelText: f.label, isDense: true, border: const OutlineInputBorder(), hintText: f.date ? 'YYYY-MM-DD' : null),
              ),
            const SizedBox(height: 10),
          ],
        ];
}

/// The web's prompt window (showModal with a text box): the text typed, or null (Cancel). An empty box is refused ("This field is required").
Future<String?> textDialog(BuildContext context,
        {required String title, required String body, String placeholder = '', required String button, String initial = '', bool multiline = false, bool danger = false}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(title: title, body: body, placeholder: placeholder, button: button, initial: initial, multiline: multiline, danger: danger),
    );

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.body, required this.placeholder, required this.button, required this.initial, required this.multiline, required this.danger});
  final String title, body, placeholder, button, initial;
  final bool multiline, danger;
  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _c = TextEditingController(text: widget.initial);
  String _err = '';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final v = _c.text.trim();
    if (v.isEmpty) return setState(() => _err = 'This field is required');
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.body),
          const SizedBox(height: 10),
          TextField(
            key: const Key('dialog-input'),
            controller: _c,
            autofocus: true,
            minLines: widget.multiline ? 3 : 1,
            maxLines: widget.multiline ? 6 : 1,
            decoration: InputDecoration(hintText: widget.placeholder, border: const OutlineInputBorder(), errorText: _err.isEmpty ? null : _err),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            key: const Key('dialog-ok'),
            style: widget.danger ? FilledButton.styleFrom(backgroundColor: _bad) : null,
            onPressed: _ok,
            child: Text(widget.button),
          ),
        ],
      );
}
