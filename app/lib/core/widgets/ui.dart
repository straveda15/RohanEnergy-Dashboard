import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Pieces every page is built from, so they look alike: filter bar, note, figure tiles.

/// The web's `.filter-bar`: a white card holding a page's filters. The filters wrap; none runs off the screen. On a phone only the first
/// line (the search box) shows, with a "Filters" button for the rest, so the page's figures start near the top.
class FilterPanel extends StatefulWidget {
  const FilterPanel({super.key, required this.children, this.margin = EdgeInsets.zero, this.active = 0});
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  /// How many filters are set; shown on the button while they are folded away.
  final int active;

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final folds = MediaQuery.sizeOf(context).width < 600 && widget.children.length > 1;
    final n = widget.active;
    return Container(
      width: double.infinity,
      margin: widget.margin,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(appRadius)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!folds) ...widget.children else ...[
          widget.children.first,
          if (_open) ...widget.children.skip(1),
          InkWell(
            key: const Key('filters-toggle'),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 9, 4, 2),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.tune, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(_open ? 'Hide filters' : (n > 0 ? 'Filters ($n)' : 'Filters'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
                Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18, color: AppColors.primary),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// A row of choices that wraps onto more lines instead of scrolling out of sight.
class ChipWrap extends StatelessWidget {
  const ChipWrap({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(width: double.infinity, child: Wrap(spacing: 6, runSpacing: 6, children: children));
}

/// A filter or choice chip, sized for a phone.
class AppChip extends StatelessWidget {
  const AppChip(this.label, {super.key, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilterChip(
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        showCheckmark: false,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      );
}

/// Grey helper text under a title: two lines, the rest on tap.
class ClampText extends StatefulWidget {
  const ClampText(this.text, {super.key, this.lines = 2});
  final String text;
  final int lines;

  @override
  State<ClampText> createState() => _ClampTextState();
}

class _ClampTextState extends State<ClampText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 12, height: 1.4, color: AppColors.muted);
    return LayoutBuilder(builder: (context, box) {
      final long = (TextPainter(text: TextSpan(text: widget.text, style: style), maxLines: widget.lines, textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))
            ..layout(maxWidth: box.maxWidth))
          .didExceedMaxLines;
      return InkWell(
        onTap: long ? () => setState(() => _open = !_open) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.text, style: style, maxLines: _open ? null : widget.lines, overflow: _open ? null : TextOverflow.ellipsis),
          if (long) Text(_open ? 'Show less' : 'Read more', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
        ]),
      );
    });
  }
}

/// An explanation: two lines, the rest on tap, so it does not push the page's content off the screen.
class InfoNote extends StatefulWidget {
  const InfoNote(this.text, {super.key, this.lines = 2, this.margin = const EdgeInsets.only(bottom: 10)});
  final String text;
  final int lines;
  final EdgeInsetsGeometry margin;

  @override
  State<InfoNote> createState() => _InfoNoteState();
}

class _InfoNoteState extends State<InfoNote> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 12, height: 1.4, color: AppColors.primaryDark.withValues(alpha: .9));
    return Padding(
      padding: widget.margin,
      child: Material(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(8),
        child: LayoutBuilder(builder: (context, box) {
          final long = (TextPainter(text: TextSpan(text: widget.text, style: style), maxLines: widget.lines, textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))
                ..layout(maxWidth: box.maxWidth - 46))
              .didExceedMaxLines;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: long ? () => setState(() => _open = !_open) : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline, size: 15, color: AppColors.primary)),
                const SizedBox(width: 7),
                Expanded(child: Text(widget.text, style: style, maxLines: _open ? null : widget.lines, overflow: _open ? null : TextOverflow.ellipsis)),
                SizedBox(width: 16, child: long ? Icon(_open ? Icons.expand_less : Icons.expand_more, size: 16, color: AppColors.primary) : null),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

/// The web's metric cards: white, with a coloured left edge.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.sub, this.accent = AppColors.primary, this.valueColor, this.valueKey});
  final String label, value;
  final Key? valueKey;
  final String? sub;
  final Color accent;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(appRadius), border: Border.all(color: AppColors.border)),
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: accent, width: 3))),
          padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.muted)),
            const SizedBox(height: 2),
            Text(value, key: valueKey, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: valueColor ?? AppColors.text)),
            if (sub != null && sub!.isNotEmpty) Text(sub!, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
          ]),
        ),
      );
}

/// Figure tiles in rows of two (three on a wide screen), each row's tiles the same height.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 640 ? 3 : 2;
        return Column(children: [
          for (var i = 0; i < children.length; i += cols)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // a last tile on its own takes the whole row
                  for (var j = 0; j < (children.length - i == 1 ? 1 : cols); j++) ...[
                    if (j > 0) const SizedBox(width: 8),
                    Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
                  ],
                ]),
              ),
            ),
        ]);
      });
}
