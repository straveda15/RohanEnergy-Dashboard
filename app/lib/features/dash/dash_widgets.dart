import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../core/util/json.dart';

/// The pieces of the Dashboard and Raw Data pages. Every number and text comes from the server (app-dash.php), already worked out and
/// written the way the web writes it; these widgets only draw them.

Color hexColor(String h, [Color fallback = const Color(0xFF888888)]) {
  var s = h.trim().replaceFirst('#', '');
  if (s.length == 3) s = s.split('').map((c) => '$c$c').join();
  final v = int.tryParse(s, radix: 16);
  return v == null || s.length != 6 ? fallback : Color(0xFF000000 | v);
}

/// A metric tile's left border: the web's .mc.bl / .gr / .am / .pu, or the colour the server gives.
Color toneColor(String t) => switch (t) {
      'bl' => const Color(0xFF1A56DB),
      'gr' => const Color(0xFF0E9F6E),
      'am' => const Color(0xFFD97706),
      'pu' => const Color(0xFF7C3AED),
      _ => hexColor(t, const Color(0xFFE5E7EB)),
    };

/// The state badges (.bBH, .bCG, .bMP, .bUP).
(Color, Color) stateBadge(String cls) => switch (cls) {
      'bBH' => (const Color(0xFFEBF2FF), const Color(0xFF1A56DB)),
      'bCG' => (const Color(0xFFE8F5F0), const Color(0xFF065F46)),
      'bMP' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      'bUP' => (const Color(0xFFF3F0FF), const Color(0xFF6D28D9)),
      _ => (const Color(0xFFF3F4F6), const Color(0xFF374151)),
    };

const muted = Color(0xFF6B7280);
const faint = Color(0xFF9CA3AF);

/// The chart's y axis: (v/1000).toFixed(0)+'K'
String kTick(double v) => '${(v / 1000).round()}K';

num _num(Object? v) => v is num ? v : 0;
List<double> nums(Object? l) => [for (final x in (l as List? ?? const [])) _num(x).toDouble()];

class StateBadge extends StatelessWidget {
  const StateBadge(this.text, this.cls, {super.key});
  final String text, cls;
  @override
  Widget build(BuildContext context) {
    final c = stateBadge(cls);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(color: c.$1, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.$2)),
    );
  }
}

/// A download button in the corner of a tile / chart (the web's dl-btn).
class DlButton extends StatelessWidget {
  const DlButton({super.key, required this.onPressed, this.tooltip = 'Download Excel'});
  final VoidCallback onPressed;
  final String tooltip;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        iconSize: 18,
        color: muted,
        onPressed: onPressed,
        icon: const Icon(Icons.download_outlined),
      );
}

/// One metric tile: label + month-over-month badge, the value, the line under it.
class MetricTile extends StatelessWidget {
  const MetricTile(this.m, {super.key, required this.onDownload});
  final J m;
  final VoidCallback onDownload;
  @override
  Widget build(BuildContext context) {
    final b = m.obj('badge');
    final bc = b.i('dir') > 0 ? const Color(0xFF059669) : (b.i('dir') < 0 ? const Color(0xFFDC2626) : muted);
    return Container(
      key: Key('metric-${m.s('key')}'),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE5E7EB))),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 3, color: toneColor(m.s('tone'))),   // the web's coloured left edge (.mc.bl / .gr / .am / .pu)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 0, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: m.s('label')),
                  if (m.has('badge')) TextSpan(text: ' ${b.s('text')}', style: TextStyle(fontSize: 10, color: bc)),
                ]), style: const TextStyle(fontSize: 12, color: muted)),
                const SizedBox(height: 2),
                Text(m.s('value'), key: Key('metric-${m.s('key')}-value'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF1A1A2E))),
                Text.rich(TextSpan(children: [
                  TextSpan(text: m.s('sub')),
                  if (m.has('vs')) TextSpan(text: ' ${m.s('vs')}', style: const TextStyle(fontSize: 10, color: faint)),
                ]), style: const TextStyle(fontSize: 11.5, color: muted)),
              ]),
            ),
          ),
          Align(alignment: Alignment.topRight, child: DlButton(onPressed: onDownload, tooltip: 'Download ${m.s('label')} (Excel)')),
        ]),
      ),
    );
  }
}

/// A white card with a title, a line under it and a download button (the web's .cc / .ct / .cs).
class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, this.sub, required this.child, this.onDownload});
  final String title;
  final String? sub;
  final Widget child;
  final VoidCallback? onDownload;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE5E7EB))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1A1A2E))),
                if (sub != null) Text(sub!, style: const TextStyle(fontSize: 11.5, color: faint)),
              ]),
            ),
            if (onDownload != null) DlButton(onPressed: onDownload!, tooltip: 'Download $title (Excel)'),
          ]),
          const SizedBox(height: 8),
          Padding(padding: const EdgeInsets.only(right: 8), child: child),
        ]),
      );
}

class Legend extends StatelessWidget {
  const Legend(this.items, {super.key});
  final List<(String, Color)> items;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 12, runSpacing: 4, children: [
        for (final (l, c) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 5),
            Text(l, style: const TextStyle(fontSize: 11.5, color: Color(0xFF374151))),
          ]),
      ]);
}

const _tickStyle = TextStyle(fontSize: 10, color: muted);
const _noTitles = AxisTitles(sideTitles: SideTitles(showTitles: false));

/// x labels: about [ticks] of them (Chart.js maxTicksLimit on a phone = 5)
AxisTitles _xLabels(List<String> labels, {int ticks = 5}) {
  final step = math.max(1, (labels.length / ticks).ceil());
  return AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 22,
      interval: 1,
      getTitlesWidget: (v, meta) {
        final i = v.round();
        if (i < 0 || i >= labels.length || i % step != 0 || (v - i).abs() > 0.01) return const SizedBox.shrink();
        return SideTitleWidget(meta: meta, space: 4, child: Text(labels[i], style: _tickStyle));
      },
    ),
  );
}

AxisTitles _yK() => AxisTitles(
    sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 40,
        getTitlesWidget: (v, meta) => v == meta.max && v != meta.min && (meta.max - meta.min) / meta.appliedInterval % 1 != 0
            ? const SizedBox.shrink()
            : SideTitleWidget(meta: meta, space: 4, child: Text(kTick(v), style: _tickStyle))));

FlGridData get _grid => FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => const FlLine(color: Color(0x0D000000), strokeWidth: 1));

const _tipStyle = TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500);

/// 1 — Cumulative daily sales, by state (filled lines)
class CumulativeChart extends StatelessWidget {
  const CumulativeChart(this.c, {super.key});
  final J c;
  @override
  Widget build(BuildContext context) {
    final labels = c.strings('labels');
    final series = c.list('series');
    if (labels.isEmpty) return const _NoData();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Legend([for (final s in series) (s.s('label'), hexColor(s.s('color')))]),
      const SizedBox(height: 8),
      SizedBox(
        height: 220,
        child: LineChart(
          duration: Duration.zero,
          LineChartData(
            minY: 0,
            minX: 0,
            maxX: math.max(1, labels.length - 1).toDouble(),
            gridData: _grid,
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(leftTitles: _yK(), bottomTitles: _xLabels(labels), topTitles: _noTitles, rightTitles: _noTitles),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem('${spots.first == s ? '${labels[s.x.round()]}\n' : ''}${series[s.barIndex].s('label')}: ${fmtN(s.y)}', _tipStyle.copyWith(color: s.bar.color == null ? Colors.white : Color.lerp(s.bar.color, Colors.white, .55))),
                ],
              ),
            ),
            lineBarsData: [
              for (final s in series)
                LineChartBarData(
                  spots: [for (final (i, v) in nums(s['data']).indexed) FlSpot(i.toDouble(), v)],
                  color: hexColor(s.s('color')),
                  barWidth: 2,
                  isCurved: true,
                  curveSmoothness: .3,
                  preventCurveOverShooting: true,
                  dotData: FlDotData(getDotPainter: (_, _, bar, _) => FlDotCirclePainter(radius: 1.6, color: bar.color ?? Colors.grey, strokeWidth: 0)),
                  belowBarData: BarAreaData(show: true, color: hexColor(s.s('color')).withAlpha(0x28)),
                ),
            ],
          ),
        ),
      ),
    ]);
  }
}

/// Vertical bars (2 — volume by state, 6 — daily sales per day) and stacked bars (4 — daily sales by product).
class BarsChart extends StatelessWidget {
  const BarsChart({super.key, required this.labels, required this.series, this.wrapLabels = false, this.ticks = 5, this.radius = 3, this.barColors});

  /// one entry per bar group; series: (name, colour, values) — more than one = stacked
  final List<String> labels;
  final List<(String, Color, List<double>)> series;
  final bool wrapLabels;
  final int ticks;
  final double radius;

  /// one series: a colour per bar (volume by state: each state's colour)
  final List<Color>? barColors;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const _NoData();
    return LayoutBuilder(builder: (context, box) {
      final w = math.max(2.0, math.min(28.0, (box.maxWidth - 44) / labels.length * .7));
      return SizedBox(
        height: 220,
        child: BarChart(
          duration: Duration.zero,
          BarChartData(
            minY: 0,
            gridData: _grid,
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: _yK(),
              bottomTitles: wrapLabels
                  ? AxisTitles(
                      sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget: (v, meta) => SideTitleWidget(
                              meta: meta,
                              space: 3,
                              child: Text(labels[v.round()].replaceAll(' ', '\n'), textAlign: TextAlign.center, style: _tickStyle.copyWith(fontSize: 9, height: 1.1)))))
                  : _xLabels(labels, ticks: ticks),
              topTitles: _noTitles,
              rightTitles: _noTitles,
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                  [labels[gi], for (final s in series) if (s.$3[gi] != 0 || series.length == 1) '${series.length > 1 ? '${s.$1}: ' : ''}${fmtN(s.$3[gi])}'].join('\n'),
                  _tipStyle,
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < labels.length; i++)
                BarChartGroupData(x: i, barRods: [
                  series.length == 1
                      ? BarChartRodData(toY: series[0].$3[i], color: barColors?.elementAtOrNull(i) ?? series[0].$2, width: w, borderRadius: BorderRadius.vertical(top: Radius.circular(radius)))
                      : BarChartRodData(
                          toY: series.fold<double>(0, (t, s) => t + s.$3[i]),
                          width: w,
                          color: Colors.transparent,
                          borderRadius: BorderRadius.zero,
                          rodStackItems: () {
                            var y = 0.0;
                            return [for (final s in series) BarChartRodStackItem(y, y += s.$3[i], s.$2)];
                          }(),
                        ),
                ]),
            ],
          ),
        ),
      );
    });
  }
}

/// 3 — volume by product (doughnut) with the tooltip texts as its legend
class ProductDonut extends StatelessWidget {
  const ProductDonut(this.c, {super.key});
  final J c;
  @override
  Widget build(BuildContext context) {
    final data = nums(c['data']);
    final colors = c.strings('colors');
    final tips = c.strings('tips');
    if (data.isEmpty) return const _NoData();
    final total = data.fold<double>(0, (a, b) => a + b);
    return Column(children: [
      SizedBox(
        height: 190,
        child: PieChart(
          duration: Duration.zero,
          PieChartData(
            centerSpaceRadius: 48,
            sectionsSpace: 2,
            startDegreeOffset: -90,
            sections: [
              for (final (i, v) in data.indexed)
                PieChartSectionData(value: total > 0 ? v : 1, color: hexColor(colors.elementAtOrNull(i) ?? ''), radius: 42, showTitle: false),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, t) in tips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: hexColor(colors.elementAtOrNull(i) ?? ''), borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 6),
              Expanded(child: Text(t, key: Key('product-tip-$i'), style: const TextStyle(fontSize: 12, color: Color(0xFF374151)))),
            ]),
          ),
      ]),
    ]);
  }
}

/// 5 — volume by Regional Office: one row per office (the web gives each office its own row on phones too)
class RoBars extends StatelessWidget {
  const RoBars(this.c, {super.key});
  final J c;
  @override
  Widget build(BuildContext context) {
    final labels = c.strings('labels');
    final names = c.strings('names');
    final data = nums(c['data']);
    if (labels.isEmpty) return const _NoData();
    final mx = data.fold<double>(0, math.max);
    return Column(children: [
      for (final (i, l) in labels.indexed)
        Tooltip(
          message: '${names.elementAtOrNull(i) ?? l}: ${fmtN(data[i])} L',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 104, child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF374151)))),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, b) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: mx > 0 ? math.max(1, b.maxWidth * data[i] / mx) : 1,
                      height: 16,
                      decoration: BoxDecoration(color: const Color(0x551A56DB), border: Border.all(color: const Color(0xFF1A56DB)), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 52, child: Text(kTick(data[i]), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: muted))),
            ]),
          ),
        ),
    ]);
  }
}

/// The State × Month heatmap: the state column stays put, the months scroll.
class Heatmap extends StatelessWidget {
  const Heatmap(this.h, {super.key});
  final J h;
  @override
  Widget build(BuildContext context) {
    final months = h.list('months');
    final rows = h.list('rows');
    if (rows.isEmpty) return const _NoData();
    const rh = 30.0, hh = 28.0;
    const head = TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF374151));
    Widget cell(Widget child, {Color? bg, double w = 84, double h = rh}) => Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, border: const Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
          child: child,
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        cell(const Align(alignment: Alignment.centerLeft, child: Text('State', style: head)), w: 112, h: hh),
        for (final r in rows) cell(Align(alignment: Alignment.centerLeft, child: Text(r.s('state'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500))), w: 112),
      ]),
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [for (final m in months) cell(Text(m.s('label'), style: head), h: hh), cell(const Text('Total', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)), h: hh, w: 76)]),
            for (final r in rows)
              Row(key: Key('heat-${r.s('state')}'), children: [
                for (final c in r.list('cells'))
                  Tooltip(
                    message: c.s('title'),
                    child: cell(Text(c.s('text'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: hexColor(c.s('fg')))), bg: hexColor(c.s('bg'))),
                  ),
                cell(Text(r.s('total'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)), bg: const Color(0xFFF9FAFB), w: 76),
              ]),
          ]),
        ),
      ),
    ]);
  }
}

class _NoData extends StatelessWidget {
  const _NoData();
  @override
  Widget build(BuildContext context) => const SizedBox(height: 60, child: Center(child: Text('No data for this selection', style: TextStyle(color: faint, fontSize: 12))));
}

/// The widths of the raw table's columns (the web's table sizes itself; here a column keeps its width while scrolling).
double rawColWidth(String k) => switch (k) {
      'date' => 92,
      'outlet' => 230,
      'roCode' => 86,
      'district' => 120,
      'state' => 124,
      'salesArea' => 160,
      'ro' => 160,
      'zone' => 112,
      'item' => 180,
      'ea' => 64,
      'vol' => 84,
      'invoiceNo' => 136,
      'invoiceAmount' => 96,
      'paymentStatus' => 180,
      _ => 112,
    };

/// One sales row as a phone shows it: outlet and litres, then the date, state, product, place and the other columns this user sees.
class RecordBody extends StatelessWidget {
  const RecordBody({super.key, required this.cols, required this.cells, required this.stateClass, this.text, this.onOutlet});
  final List<J> cols;
  final List<String> cells;
  final String stateClass;

  /// draws a value (Raw Data highlights the search in it)
  final Widget Function(String key, String value, {TextStyle? style})? text;
  final VoidCallback? onOutlet;

  @override
  Widget build(BuildContext context) {
    final ix = {for (final (i, c) in cols.indexed) c.s('key'): i};
    String v(String k) => ix.containsKey(k) ? (cells.elementAtOrNull(ix[k]!) ?? '') : '';
    String join(List<String> keys) => [for (final k in keys) if (v(k).isNotEmpty) v(k)].join(' · ');
    final place = join(['roCode', 'district', 'salesArea']), office = join(['ro', 'zone']);
    const shown = {'outlet', 'date', 'state', 'vol', 'ea', 'roCode', 'district', 'salesArea', 'ro', 'zone', 'item'};
    final others = [for (final c in cols) if (!shown.contains(c.s('key')) && !_blank.contains(v(c.s('key')))) (c.s('label'), v(c.s('key')))];
    const title = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF1A56DB));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: v('outlet').isEmpty
              ? const SizedBox()
              : InkWell(onTap: onOutlet, child: text?.call('outlet', v('outlet'), style: title) ?? Text(v('outlet'), style: title)),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (ix.containsKey('vol')) Text('${v('vol')} L', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          if (ix.containsKey('ea')) Text('${v('ea')} EA', style: const TextStyle(fontSize: 11.5, color: muted)),
        ]),
      ]),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (v('date').isNotEmpty) Text(v('date'), style: const TextStyle(fontSize: 12, color: muted)),
        if (v('state').isNotEmpty) StateBadge(v('state'), stateClass),
        if (v('item').isNotEmpty) Text(v('item'), style: const TextStyle(fontSize: 12, color: Color(0xFF374151))),
      ]),
      if (place.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(place, style: const TextStyle(fontSize: 11.5, color: muted))),
      if (office.isNotEmpty) Text(office, style: const TextStyle(fontSize: 11.5, color: faint)),
      // the other columns, the empty ones left out
      if (others.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(spacing: 12, runSpacing: 2, children: [
            for (final (label, value) in others)
              Text.rich(TextSpan(children: [
                TextSpan(text: '$label ', style: const TextStyle(color: faint)),
                TextSpan(text: value, style: const TextStyle(color: Color(0xFF374151))),
              ]), style: const TextStyle(fontSize: 11.5)),
          ]),
        ),
    ]);
  }
}

/// What a cell with nothing in it says.
const _blank = {'', '—', '---', '-'};

/// The keys the web highlights the search in (rawCellHtml hl()).
const _hlKeys = {'outlet', 'roCode', 'state', 'salesArea', 'ro', 'zone', 'item', 'district'};

/// The raw table: a header you tap to sort, rows drawn as they scroll into view, the "Showing x of y rows" footer.
class RawTable extends StatelessWidget {
  const RawTable({super.key, required this.raw, required this.onSort, required this.onOutlet, required this.onMore, this.sortable = true, this.shrink = false, this.above = const []});
  final J raw;
  final void Function(String key)? onSort;
  final void Function(String outlet) onOutlet;
  final void Function(int n) onMore;
  final bool sortable;

  /// inside another list (the Dashboard): fixed height
  final bool shrink;

  /// on a phone: what stands above the rows and scrolls away with them (filters, count)
  final List<Widget> above;

  @override
  Widget build(BuildContext context) {
    final cols = raw.list('cols');
    final rows = raw.list('rows');
    final sort = raw.s('sort'), dir = raw.i('dir');
    final q = raw.s('q').toLowerCase();
    // a phone cannot show a dozen columns side by side: each row becomes a card there
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final width = cols.fold<double>(0, (t, c) => t + rawColWidth(c.s('key')) + 12) + 8;
    final ix = {for (final (i, c) in cols.indexed) c.s('key'): i};
    Widget text(String k, String v, {TextStyle? style}) {
      final st = style ?? const TextStyle(fontSize: 12);
      final i = q.isEmpty || !_hlKeys.contains(k) ? -1 : v.toLowerCase().indexOf(q);
      if (i < 0) return Text(v, maxLines: 2, overflow: TextOverflow.ellipsis, style: st);
      return Text.rich(
          TextSpan(children: [
            TextSpan(text: v.substring(0, i)),
            TextSpan(text: v.substring(i, i + q.length), style: const TextStyle(backgroundColor: Color(0xFFFEF08A))),
            TextSpan(text: v.substring(i + q.length)),
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: st);
    }

    Widget cellOf(J r, String k, String v) {
      final right = k == 'ea' || k == 'vol' || k == 'invoiceAmount';
      final Widget child = switch (k) {
        'outlet' => InkWell(onTap: () => onOutlet(r.s('outlet')), child: text(k, v, style: const TextStyle(fontSize: 12, color: Color(0xFF1A56DB)))),
        'state' => Align(alignment: Alignment.centerLeft, child: StateBadge(v, r.s('state_class'))),
        'vol' => Text(v, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        'roCode' || 'zone' => text(k, v, style: const TextStyle(fontSize: 12, color: faint)),
        'salesArea' => text(k, v, style: const TextStyle(fontSize: 11.5, color: muted)),
        _ => text(k, v, style: const TextStyle(fontSize: 12)),
      };
      return Container(width: rawColWidth(k), margin: const EdgeInsets.only(right: 12), alignment: right ? Alignment.centerRight : Alignment.centerLeft, child: child);
    }

    final header = Container(
      color: const Color(0xFFF9FAFB),
      padding: const EdgeInsets.only(left: 8),
      height: 36,
      child: Row(children: [
        for (final c in cols)
          InkWell(
            key: Key('raw-sort-${c.s('key')}'),
            onTap: sortable && onSort != null ? () => onSort!(c.s('key')) : null,
            child: Container(
              width: rawColWidth(c.s('key')),
              margin: const EdgeInsets.only(right: 12),
              alignment: Alignment.centerLeft,
              child: Text('${c.s('label')}${sortable && c.s('key') == sort ? (dir > 0 ? ' ▲' : ' ▼') : ''}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted)),
            ),
          ),
      ]),
    );
    final more = raw.sn('more_text');
    Widget row(int i) {
      if (i == rows.length) {
        return Container(
          key: const Key('raw-more'),
          color: const Color(0xFFF9FAFB),
          padding: const EdgeInsets.all(10),
          alignment: Alignment.centerLeft,
          child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(more!, style: const TextStyle(color: muted, fontSize: 12)),
            OutlinedButton(key: const Key('raw-more-500'), onPressed: () => onMore(500), child: const Text('Show 500 more')),
            OutlinedButton(key: const Key('raw-more-all'), onPressed: () => onMore(1000000000), child: const Text('Show all')),
          ]),
        );
      }
      final r = rows[i];
      final cells = r.strings('cells');
      return Container(
        key: Key('raw-row-$i'),
        padding: const EdgeInsets.only(left: 8, top: 6, bottom: 6),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
        child: Row(children: [for (final c in cols) cellOf(r, c.s('key'), cells.elementAtOrNull(ix[c.s('key')]!) ?? '')]),
      );
    }

    final n = rows.length + (more == null ? 0 : 1);
    const none = SizedBox(height: 80, child: Center(child: Text('No records for this selection', style: TextStyle(color: faint))));
    if (narrow) {
      final labels = {for (final c in cols) c.s('key'): c.s('label')};
      Widget card(int i) {
        if (i == rows.length) return row(i);
        final r = rows[i];
        return Container(
          key: Key('raw-row-$i'),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE5E7EB))),
          child: RecordBody(
            cols: cols,
            cells: r.strings('cells'),
            stateClass: r.s('state_class'),
            text: text,
            onOutlet: () => onOutlet(r.s('outlet')),
          ),
        );
      }

      final sortBar = !sortable || onSort == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: PopupMenuButton<String>(
                key: const Key('raw-sort'),
                onSelected: onSort,
                itemBuilder: (_) => [
                  for (final c in cols)
                    PopupMenuItem(
                        key: Key('raw-sort-${c.s('key')}'),
                        value: c.s('key'),
                        child: Text(c.s('label'), style: TextStyle(fontWeight: c.s('key') == sort ? FontWeight.w700 : FontWeight.w400))),
                ],
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(dir > 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 16, color: muted),
                  const SizedBox(width: 4),
                  Text('Sorted by ${labels[sort] ?? sort}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
                  const Icon(Icons.arrow_drop_down, size: 18, color: muted),
                ]),
              ),
            );
      if (shrink) {
        return SizedBox(
          height: rows.isEmpty ? 80 : 420,
          child: rows.isEmpty ? none : ListView.builder(key: const Key('raw-list'), padding: const EdgeInsets.only(right: 8), itemCount: n, itemBuilder: (_, i) => card(i)),
        );
      }
      final top = [...above, sortBar];
      return ListView.builder(
        key: const Key('raw-list'),
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: top.length + (rows.isEmpty ? 1 : n),
        itemBuilder: (_, i) => i < top.length ? top[i] : Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: rows.isEmpty ? none : card(i - top.length)),
      );
    }
    final body = rows.isEmpty ? none : ListView.builder(key: const Key('raw-list'), itemCount: n, itemBuilder: (_, i) => row(i));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: math.max(width, MediaQuery.sizeOf(context).width),
        height: shrink ? (rows.isEmpty ? 120 : 420) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, Expanded(child: body)]),
      ),
    );
  }
}
