import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart';
import 'users_data.dart';

/// The pieces of the user pages and forms (Phase 9): the zone / state picker, the sales area picker, page access, the readable password, a person's
/// row and its actions. What they show comes from the server (users_view / user_form).

const kHpcl = Color(0xFF1E40AF), kRohan = Color(0xFF047857);

class OrgChip extends StatelessWidget {
  const OrgChip(this.org, this.text, {super.key});
  final String org, text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: (org == 'hpcl' ? kHpcl : (org == 'rohan' ? kRohan : const Color(0xFF7C3AED))).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: org == 'hpcl' ? kHpcl : (org == 'rohan' ? kRohan : const Color(0xFF7C3AED)))),
  );
}

/// orders.js zonePicker / statePicker: a zone per row with a three-way box (all / some / none); opened, its regions (or states) as tick-boxes.
/// [states]: a state listed under several zones is one state (its boxes move together).
class ZonePicker extends StatefulWidget {
  const ZonePicker({super.key, required this.zones, required this.onChanged, this.states = false, this.emptyText = 'No zones are available.'});
  final List<PickZone> zones;
  final VoidCallback onChanged;
  final bool states;
  final String emptyText;
  @override
  State<ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends State<ZonePicker> {
  final open = <String>{};
  @override
  Widget build(BuildContext context) {
    if (widget.zones.isEmpty) return Hint(widget.emptyText);
    final outline = Theme.of(context).colorScheme.outline;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          for (final z in widget.zones) ...[
            InkWell(
              key: Key('zp-open-${z.name}'),
              onTap: () => setState(() => open.contains(z.name) ? open.remove(z.name) : open.add(z.name)),
              child: Row(
                children: [
                  Checkbox(
                    key: Key('zp-zone-${z.name}'),
                    tristate: true,
                    value: z.head,
                    onChanged: (_) {
                      pickZone(widget.zones, z, z.head != true, states: widget.states);
                      widget.onChanged();
                    },
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: z.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (z.zone.isNotEmpty) TextSpan(text: '  ${z.zone}', style: TextStyle(fontSize: 12, color: outline)),
                        ],
                      ),
                    ),
                  ),
                  Text('${z.boxes.where((b) => b.on).length}/${z.boxes.length}', style: TextStyle(fontSize: 12, color: outline)),
                  Icon(open.contains(z.name) ? Icons.expand_less : Icons.expand_more, color: outline),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            if (open.contains(z.name))
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final b in z.boxes)
                      FilterChip(
                        key: Key('zp-box-${z.name}-${b.value}'),
                        label: Text(b.name),
                        selected: b.on,
                        visualDensity: VisualDensity.compact,
                        onSelected: (v) {
                          pickBox(widget.zones, b, v, states: widget.states);
                          widget.onChanged();
                        },
                      ),
                  ],
                ),
              ),
            if (z != widget.zones.last) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

/// orders.js saBox: the sales areas of one region as tick-boxes, Select all / Clear, "n of m selected".
class SalesAreaPicker extends StatelessWidget {
  const SalesAreaPicker({super.key, required this.region, required this.list, required this.on, required this.onChanged, this.info});
  final String region;
  final List<String> list;

  /// The server's sa_info of this region: sales area -> {n: SAP numbers, d: districts} (the web's "· 12 SAP" / "no SAP numbers yet").
  final J? info;
  final Set<String> on;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    if (region.isEmpty) return const Hint('Choose a region to see its sales areas.');
    if (list.isEmpty) return const Hint('No sales areas are listed for this region.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            TextButton(
              key: const Key('sa-all'),
              onPressed: () {
                on.addAll(list);
                onChanged();
              },
              child: const Text('Select all'),
            ),
            TextButton(
              key: const Key('sa-none'),
              onPressed: () {
                on.removeAll(list);
                onChanged();
              },
              child: const Text('Clear'),
            ),
            const Spacer(),
            Text('${list.where(on.contains).length} of ${list.length} selected', key: const Key('sa-count'), style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.outline)),
          ],
        ),
        if (info != null && list.any((d) => info![d] != null && info!.obj(d).i('n') == 0))
          const Hint('An officer who handles only sales areas marked “no SAP numbers yet” sees nothing: no outlet in the SAP list carries that sales area.'),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final d in list)
              FilterChip(
                key: Key('sa-$d'),
                label: Text(info == null || info![d] == null ? d : (info!.obj(d).i('n') > 0 ? '$d · ${info!.obj(d).i('n')} SAP' : '$d · no SAP numbers yet')),
                tooltip: info == null || info![d] == null ? null : info!.obj(d).strings('d').join(', '),
                selected: on.contains(d),
                visualDensity: VisualDensity.compact,
                onSelected: (v) {
                  v ? on.add(d) : on.remove(d);
                  onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// orders.js pagesBlock: the pages of this kind of user, ticked unless switched off.
class PageAccess extends StatelessWidget {
  const PageAccess({super.key, required this.pages, required this.onChanged});
  final List<PageBox> pages;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Page access',
    sub: 'Tick the pages this user can see. A page that is not ticked is hidden from their menu (they can still open the Profile page). Takes effect the next time they open the portal.',
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final p in pages)
            FilterChip(
              key: Key('pg-${p.id}'),
              label: Text(p.label),
              selected: p.on,
              visualDensity: VisualDensity.compact,
              onSelected: (v) {
                p.on = v;
                onChanged();
              },
            ),
        ],
      ),
    ],
  );
}

/// orders.js pwCell: hidden until the eye is pressed; who set it last (a change by the officer themselves stands out).
class PasswordLine extends StatefulWidget {
  const PasswordLine(this.p, {super.key, required this.id});
  final J? p;
  final String id;
  @override
  State<PasswordLine> createState() => _PasswordLineState();
}

class _PasswordLineState extends State<PasswordLine> {
  bool show = false;
  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    if (p == null) return const SizedBox.shrink();
    final outline = Theme.of(context).colorScheme.outline;
    if (p.has('recorded') && !p.b('recorded')) {
      return Text('Password not recorded · ${p.s('hint')}', style: TextStyle(fontSize: 12.5, color: outline));
    }
    final who = '${p.s('who')}${p.s('when').isEmpty ? '' : ' · ${p.s('when')}'}';
    return Row(
      children: [
        Text(show ? p.s('value') : '••••••••', key: Key('pw-${widget.id}'), style: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'monospace')),
        IconButton(
          key: Key('pw-eye-${widget.id}'),
          tooltip: 'Show / hide password',
          visualDensity: VisualDensity.compact,
          icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
          onPressed: () => setState(() => show = !show),
        ),
        if (show)
          IconButton(
            tooltip: 'Copy',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy, size: 16),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: p.s('value')));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password copied')));
            },
          ),
        Expanded(
          child: Text(who, style: TextStyle(fontSize: 12, color: p.b('own') ? const Color(0xFFB45309) : outline, fontWeight: p.b('own') ? FontWeight.w600 : null)),
        ),
      ],
    );
  }
}

/// A Regional Officer (or a Zone Officer's own line): region, sales areas, contact, password; the ⋮ menu has the web's buttons.
class OfficerTile extends StatelessWidget {
  const OfficerTile({super.key, required this.r, required this.onAction, this.zoneOfficer = false});
  final J r;
  final bool zoneOfficer;
  final void Function(String action) onAction;
  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final contact = [r.s('email'), r.s('mobile')].where((x) => x.isNotEmpty).join(' · ');
    return Padding(
      key: Key('user-${r.s('username')}'),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: r.s('label'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      TextSpan(text: '  @${r.s('username')}', style: TextStyle(fontSize: 12.5, color: outline)),
                    ],
                  ),
                ),
                if (zoneOfficer)
                  Text('${r.s('zone_line')} · ${r.s('reg_line')}', style: const TextStyle(fontSize: 13))
                else ...[
                  if (r.s('region_name').isNotEmpty) Text(r.s('region_name'), style: const TextStyle(fontSize: 13)),
                  Text(
                    r.strings('sales_areas').isEmpty ? 'No sales areas' : '${r.s('sales_areas_text')} (${r.s('sales_areas_count')})',
                    style: TextStyle(fontSize: 12.5, color: r.strings('sales_areas').isEmpty ? kRed : outline),
                  ),
                ],
                if (contact.isNotEmpty) Text(contact, style: TextStyle(fontSize: 12.5, color: outline)),
                if (r['password'] != null) PasswordLine(r.obj('password'), id: r.s('username')),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: Key('acts-${r.s('username')}'),
            tooltip: 'Actions',
            onSelected: onAction,
            itemBuilder: (_) => [
              if (zoneOfficer) const PopupMenuItem(value: 'ro-for', child: Text('+ Regional Officer')),
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'pw', child: Text('Reset password')),
              const PopupMenuItem(value: 'del', child: Text('Remove')),
            ],
          ),
        ],
      ),
    );
  }
}

/// The Edit / Reset password / Remove / + Regional Officer of a person's ⋮ menu. True = something changed (the page reads its list again).
Future<bool> runUserAction(BuildContext context, WidgetRef ref, String action, J r) async {
  final u = r.s('username');
  switch (action) {
    case 'edit':
      return await context.push<bool>(r.s('level') == 'regional' ? '/users/ro?u=${Uri.encodeQueryComponent(u)}' : '/users/zo?u=${Uri.encodeQueryComponent(u)}') == true;
    case 'sa-edit':
      return await context.push<bool>('/users/sa?u=${Uri.encodeQueryComponent(u)}') == true;
    case 'ro-for':
      return await context.push<bool>('/users/ro?parent=${Uri.encodeQueryComponent(u)}') == true;
    case 'pw':
      return await resetPasswordDialog(context, ref, u);
    case 'del':
      return await removeUser(context, ref, u);
  }
  return false;
}

/// orders.js openUserPw / saveUserPw.
Future<bool> resetPasswordDialog(BuildContext context, WidgetRef ref, String u) async {
  final m = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(context: context, builder: (_) => _ResetPwDialog(u));
  if (ok == true) m.showSnackBar(const SnackBar(content: Text('Password reset')));
  return ok == true;
}

/// The dialog owns its text box, so the box lives as long as the dialog (also while it closes).
class _ResetPwDialog extends ConsumerStatefulWidget {
  const _ResetPwDialog(this.u);
  final String u;
  @override
  ConsumerState<_ResetPwDialog> createState() => _ResetPwDialogState();
}

class _ResetPwDialogState extends ConsumerState<_ResetPwDialog> {
  final c = TextEditingController();
  String? err;
  bool busy = false, hide = true;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = c.text.trim();
    if (p.length < 8) return setState(() => err = passwordShort);
    setState(() {
      busy = true;
      err = null;
    });
    try {
      await ref.read(usersRepositoryProvider).act('update_user_password', {'username': widget.u, 'password': p});
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          err = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Reset password — ${widget.u}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const Key('reset-pw'),
          controller: c,
          obscureText: hide,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'New password',
            hintText: 'Min 8 characters',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
          ),
        ),
        ErrText(err ?? ''),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
      FilledButton(key: const Key('reset-pw-save'), onPressed: busy ? null : _save, child: const Text('Reset password')),
    ],
  );
}

/// orders.js deleteUser.
Future<bool> removeUser(BuildContext context, WidgetRef ref, String u) async {
  final m = ScaffoldMessenger.of(context);
  if (!await confirmDialog(context, 'Remove user', '$u will lose access immediately. Orders they created stay on record.', 'Remove', danger: true)) return false;
  try {
    await ref.read(usersRepositoryProvider).act('delete_user', {'username': u});
    m.showSnackBar(const SnackBar(content: Text('User removed')));
    return true;
  } on ApiException catch (e) {
    m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    return false;
  }
}

/// A text box of the user forms.
class FormBox extends StatelessWidget {
  const FormBox(this.c, this.label, {super.key, this.hint, this.password = false, this.keyboard, this.maxLength});
  final TextEditingController c;
  final String label;
  final String? hint;
  final bool password;
  final TextInputType? keyboard;
  final int? maxLength;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: password
        ? _PwBox(c: c, label: label, hint: hint)
        : TextField(
            controller: c,
            keyboardType: keyboard,
            maxLength: maxLength,
            autocorrect: false,
            decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), isDense: true, counterText: ''),
          ),
  );
}

class _PwBox extends StatefulWidget {
  const _PwBox({required this.c, required this.label, this.hint});
  final TextEditingController c;
  final String label;
  final String? hint;
  @override
  State<_PwBox> createState() => _PwBoxState();
}

class _PwBoxState extends State<_PwBox> {
  bool hide = true;
  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.c,
    obscureText: hide,
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
    ),
  );
}

/// A dropdown of the user forms ([options]: value, text).
class FormSelect extends StatelessWidget {
  const FormSelect({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.hint});
  final String label;
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;
  final String? hint;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label|$value|${options.map((o) => o.$1).join('|')}'),   // a new choice from outside (another Zone Officer ...) shows at once
      initialValue: options.any((o) => o.$1 == value) ? value : null,
      isExpanded: true,
      hint: hint == null ? null : Text(hint!),
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      items: [for (final o in options) DropdownMenuItem(value: o.$1, child: Text(o.$2, overflow: TextOverflow.ellipsis))],
      onChanged: (v) => onChanged(v ?? ''),
    ),
  );
}
