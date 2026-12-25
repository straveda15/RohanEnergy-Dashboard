import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui.dart';

/// Small pieces shared by the order administration screens (Phase 8).

const kInfo = Color(0xFFE1EFFE), kWarn = Color(0xFFFEF3C7), kErr = Color(0xFFFDE8E8), kGrey = Color(0xFFF3F4F6), kGreen = Color(0xFF047857), kRed = Color(0xFFC81E1E);

class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.color = kInfo, this.child});
  final String text;
  final Color color;
  final Widget? child;
  @override
  // a plain explanation folds to two lines; warnings, errors and notes with their own buttons show in full
  Widget build(BuildContext context) => child == null && color == kInfo
      ? InfoNote(text, margin: const EdgeInsets.only(top: 8))
      : Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
          child: child ?? Text(text),
        );
}

class ErrText extends StatelessWidget {
  const ErrText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13)),
        );
}

class Hint extends StatelessWidget {
  const Hint(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(text, style: TextStyle(fontSize: 12, color: color ?? Theme.of(context).colorScheme.onSurfaceVariant)),
        );
}

/// A card with a title (one of the web's "as" boxes)
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, this.sub, this.trailing, required this.children});
  final String title;
  final String? sub;
  final Widget? trailing;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ?trailing,
            ],
          ),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: ClampText(sub!)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

/// A text box whose value can also come from the server (a rate worked out from another box): the server's text is shown unless the box is being typed in.
class SyncField extends StatefulWidget {
  const SyncField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.error,
    this.enabled = true,
    this.digits = false,
    this.decimal = false,
    this.onDone,
    this.hint,
    this.dense = true,
    this.helper,
    this.maxLines = 1,
    this.upper = false,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String? label, error, hint, helper;
  final bool enabled, digits, decimal, dense, upper;
  final VoidCallback? onDone;
  final int maxLines;
  @override
  State<SyncField> createState() => _SyncFieldState();
}

class _SyncFieldState extends State<SyncField> {
  late final TextEditingController c = TextEditingController(text: widget.value);
  final f = FocusNode();
  @override
  void initState() {
    super.initState();
    f.addListener(() {
      if (!f.hasFocus) {
        widget.onDone?.call();
        if (c.text != widget.value) c.text = widget.value;
      }
    });
  }

  @override
  void didUpdateWidget(SyncField old) {
    super.didUpdateWidget(old);
    if (!f.hasFocus && c.text != widget.value) c.text = widget.value;
  }

  @override
  void dispose() {
    c.dispose();
    f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: c,
    focusNode: f,
    enabled: widget.enabled,
    maxLines: widget.maxLines,
    minLines: 1,
    keyboardType: widget.digits ? TextInputType.number : (widget.decimal ? const TextInputType.numberWithOptions(decimal: true) : (widget.maxLines > 1 ? TextInputType.multiline : TextInputType.text)),
    inputFormatters: widget.digits ? [FilteringTextInputFormatter.digitsOnly] : null,
    textCapitalization: widget.upper ? TextCapitalization.characters : TextCapitalization.none,
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      helperText: widget.helper,
      helperMaxLines: 3,
      errorText: (widget.error ?? '').isEmpty ? null : widget.error,
      errorMaxLines: 4,
      isDense: widget.dense,
      border: const OutlineInputBorder(),
    ),
  );
}

/// A label / value row (the web's "k" / "v" pairs)
class KV extends StatelessWidget {
  const KV(this.k, this.v, {super.key, this.bold = false, this.width = 150});
  final String k, v;
  final bool bold;
  final double width;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: width,
          child: Text(k, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
        ),
        Expanded(
          child: Text(v, style: TextStyle(fontSize: 13.5, fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(BuildContext context, String title, String body, String button, {bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm-ok'),
            style: danger ? FilledButton.styleFrom(backgroundColor: kRed) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(button),
          ),
        ],
      ),
    ) ==
    true;
