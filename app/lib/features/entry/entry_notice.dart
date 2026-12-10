import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// The web's notif-popup: a card at the top of the screen, apart from the short toasts, so both can show at once. A new notice replaces the
/// one showing. Red for rejected entries (12 s), green otherwise (8 s); the × closes it. [message] is "title\nbody", as the callers build it.
class EntryNotice {
  EntryNotice._();
  static OverlayEntry? _entry;
  static String? shown;   // for tests: the notice on screen

  static void show(BuildContext context, String message, {bool red = false}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    hide();
    final i = message.indexOf('\n');
    final title = i < 0 ? message : message.substring(0, i);
    final body = i < 0 ? '' : message.substring(i + 1);
    shown = message;
    late final OverlayEntry e;
    e = OverlayEntry(builder: (c) => _Card(title: title, body: body, red: red, onTime: () => _hideIf(e)));
    _entry = e;
    overlay.insert(e);
  }

  static void _hideIf(OverlayEntry e) {
    if (identical(_entry, e)) hide();
  }

  static void hide() {
    if (_entry?.mounted ?? false) _entry!.remove();
    _entry = null;
    shown = null;
  }
}

/// The card owns its timer, so the timer goes when the card does (a closed screen, or the next notice).
class _Card extends StatefulWidget {
  const _Card({required this.title, required this.body, required this.red, required this.onTime});
  final String title, body;
  final bool red;
  final VoidCallback onTime;
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(Duration(seconds: widget.red ? 12 : 8), widget.onTime);
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, body, red) = (widget.title, widget.body, widget.red);
    final edge = red ? const Color(0xFFE02424) : const Color(0xFF0E9F6E);
    return Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.paddingOf(context).top + 10,
      child: Material(
        key: const Key('entry-notice'),
        elevation: 8,
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: edge, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1A1A2E))),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(body, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                ],
              ]),
            ),
            IconButton(
              key: const Key('entry-notice-close'),
              tooltip: 'Close',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18, color: Color(0xFF9CA3AF)),
              onPressed: EntryNotice.hide,
            ),
          ]),
        ),
      ),
    );
  }
}
