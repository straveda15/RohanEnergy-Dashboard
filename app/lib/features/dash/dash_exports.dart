import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/network/api_client.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_actions.dart';
import 'dash_data.dart';
import 'dash_widgets.dart' show nums;

/// Runs a download and offers Open / Share / Save; any error is the server's message in a snack bar.
Future<void> runDownload(BuildContext context, WidgetRef ref, Future<Download> Function() get, {String preparing = 'Preparing the file…'}) async {
  final m = ScaffoldMessenger.of(context);
  m.showSnackBar(SnackBar(content: Text(preparing), duration: const Duration(seconds: 2)));
  try {
    final d = await get();
    m.hideCurrentSnackBar();
    if (context.mounted) await showFileReady(context, ref, d);
  } catch (e) {
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
  }
}

/// The Excel file behind a tile's / chart's download button (dash-reports.js dlReport).
Future<void> downloadReport(BuildContext context, WidgetRef ref, String key, [String? arg]) =>
    runDownload(context, ref, () => ref.read(dashRepositoryProvider).report(ref.read(dashFiltersProvider), key, arg), preparing: 'Preparing the Excel file…');

/// Export menu: the Executive Summary. The server writes the web's summary page (exec_html) and the phone turns it into a PDF.
Future<void> exportExecutive(BuildContext context, WidgetRef ref) => runDownload(context, ref, () async {
      final j = await ref.read(dashRepositoryProvider).execHtml(ref.read(dashFiltersProvider));
      final bytes = await ref.read(htmlToPdfProvider)(j.s('html'));
      return Download('HPCL_DEF_Executive_Summary.pdf', 'application/pdf', bytes);
    }, preparing: 'Preparing the Executive Summary…');

/// Export menu: the Dashboard as a PDF (the web prints the page): the figures, month-over-month, targets, every chart's numbers,
/// the heatmap and the top outlets, as on the screen.
Future<void> exportDashboardPdf(BuildContext context, WidgetRef ref) => runDownload(context, ref, () async {
      final v = await ref.read(dashRepositoryProvider).view(ref.read(dashFiltersProvider));
      return Download('HPCL_Dashboard.pdf', 'application/pdf', await dashboardPdf(v));
    }, preparing: 'Preparing the PDF…');

/// Export menu: the Raw Data as a PDF (the web prints the table it shows: the same rows, sort and columns).
Future<void> exportRawPdf(BuildContext context, WidgetRef ref) => runDownload(context, ref, () async {
      final st = ref.read(rawStateProvider);
      final r = await ref.read(dashRepositoryProvider).raw(ref.read(dashFiltersProvider), sort: st.sort, dir: st.dir, limit: st.limit);
      return Download('HPCL_Raw_Data.pdf', 'application/pdf', await rawPdf(r));
    }, preparing: 'Preparing the PDF…');

/// The PDF's built-in font has the Latin-1 letters and a few signs: the rest are written another way.
String _t(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    b.write(switch (r) {
      0x2192 => '->',
      0x25B2 => '+',
      0x25BC => '-',
      0x2014 || 0x2013 || 0x2022 || 0x20AC || 0x2018 || 0x2019 || 0x201C || 0x201D || 0x2026 => String.fromCharCode(r),
      0xD7 => 'x',
      _ when r < 0x100 => String.fromCharCode(r),
      _ => '?',
    });
  }
  return b.toString();
}

PdfColor _pc(String h) {
  var s = h.replaceFirst('#', '');
  if (s.length == 3) s = s.split('').map((c) => '$c$c').join();
  return PdfColor.fromInt(0xFF000000 | (int.tryParse(s, radix: 16) ?? 0x888888));
}

const _grey = PdfColor.fromInt(0xFF6B7280);
final _h2 = pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFF1A1A2E));

pw.Widget _title(String t, [String? sub]) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(_t(t), style: _h2),
        if (sub != null) pw.Text(_t(sub), style: const pw.TextStyle(fontSize: 8, color: _grey)),
      ]),
    );

pw.Widget _table(List<String> head, List<List<String>> rows, {Set<int> right = const {}, double font = 8}) => pw.TableHelper.fromTextArray(
      headers: [for (final h in head) _t(h)],
      data: [for (final r in rows) [for (final c in r) _t(c)]],
      headerStyle: pw.TextStyle(fontSize: font, fontWeight: pw.FontWeight.bold),
      cellStyle: pw.TextStyle(fontSize: font),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3F4F6)),
      cellAlignments: {for (final i in right) i: pw.Alignment.centerRight},
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColor.fromInt(0xFFE5E7EB), width: .5)),
    );

/// Bars as rows: label, bar, value (state, product, Regional Office).
pw.Widget _barList(List<String> labels, List<double> data, List<PdfColor> colors) {
  final mx = data.fold<double>(0, (a, b) => b > a ? b : a);
  return pw.Column(children: [
    for (var i = 0; i < labels.length; i++)
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(children: [
          pw.SizedBox(width: 150, child: pw.Text(_t(labels[i]), style: const pw.TextStyle(fontSize: 8), maxLines: 1)),
          pw.Expanded(
            child: pw.LayoutBuilder(
                builder: (ctx, c) => pw.Align(
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Container(width: mx > 0 && c != null ? (c.maxWidth * data[i] / mx).clamp(1, c.maxWidth) : 1, height: 8, color: colors[i % colors.length]))),
          ),
          pw.SizedBox(width: 70, child: pw.Text(fmtN(data[i]), textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 8))),
        ]),
      ),
  ]);
}

/// The dashboard's PDF, from the same view the screen shows.
Future<Uint8List> dashboardPdf(J v) async {
  final doc = pw.Document(title: 'HPCL DEF Dashboard');
  final ch = v.obj('charts');
  final st = ch.obj('state'), pr = ch.obj('product'), ro = ch.obj('ro'), tr = ch.obj('trend');
  final mom = v.obj('mom');
  final heat = v.obj('heatmap');
  final top = v.obj('top');
  final now = DateTime.now();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(24),
    header: (c) => pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF1A56DB), width: 2))),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(_t('HPCL DEF Sales Dashboard ${v.s('month_label')}'), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Text(_t('Generated ${fmtDateTime(now.toIso8601String())} • page ${c.pageNumber} of ${c.pagesCount}'), style: const pw.TextStyle(fontSize: 8, color: _grey)),
      ]),
    ),
    build: (c) => [
      pw.Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in v.list('metrics'))
          pw.Container(
            width: 180,
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border(left: pw.BorderSide(color: _pc(switch (m.s('tone')) { 'bl' => '#1a56db', 'gr' => '#0e9f6e', 'am' => '#d97706', 'pu' => '#7c3aed', final x => x }), width: 3)),
              color: const PdfColor.fromInt(0xFFF9FAFB),
            ),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(_t('${m.s('label')}${m.has('badge') ? '  ${m.obj('badge').s('text')}' : ''}'), style: const pw.TextStyle(fontSize: 8, color: _grey)),
              pw.Text(_t(m.s('value')), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
              pw.Text(_t('${m.s('sub')}${m.has('vs') ? ' ${m.s('vs')}' : ''}'), style: const pw.TextStyle(fontSize: 7.5, color: _grey)),
            ]),
          ),
      ]),
      if (v.list('targets').isNotEmpty) ...[
        _title('Target Progress'),
        _table(['Scope', 'Progress'], [for (final t in v.list('targets')) [t.s('scope'), t.s('text')]]),
      ],
      if (v.has('mom')) ...[
        _title('Month-over-month changes (${mom.i('count')})'),
        _table(['State', 'Before', 'Now', 'Change'], [for (final a in mom.list('alerts')) [a.s('state'), a.s('prev'), a.s('cur'), a.s('change')]], right: {1, 2, 3}),
      ],
      _title('Volume by state', 'MTD total (litres)'),
      _barList(st.strings('labels'), nums(st['data']), [for (final x in st.strings('colors')) _pc(x)]),
      _title('Volume by product', 'MTD split (litres)'),
      _barList(pr.strings('tips'), nums(pr['data']), [for (final x in pr.strings('colors')) _pc(x)]),
      _title('Volume by Regional Office', 'MTD total (litres)'),
      _barList(ro.strings('names'), nums(ro['data']), const [PdfColor.fromInt(0xFF1A56DB)]),
      _title('Daily sales per day', 'Total litres billed each billing day'),
      _table(['Day', 'Litres'], [for (final (i, l) in tr.strings('labels').indexed) [l, fmtN(nums(tr['data'])[i])]], right: {1}),
      _title('State × Month heatmap', 'Volume intensity by state and month'),
      _table(['State', for (final m in heat.list('months')) m.s('label'), 'Total'], [
        for (final r in heat.list('rows')) [r.s('state'), for (final x in r.list('cells')) x.s('text'), r.s('total')],
      ], right: {for (var i = 1; i <= heat.list('months').length + 1; i++) i}),
      _title('Top outlets by volume (MTD)', top.s('count_text')),
      _table(['#', 'Outlet Name', 'State', 'District', 'Regional Office', 'Sales Area', 'EA', 'Volume (L)'], [
        for (final r in top.list('rows')) [r.s('rank'), r.s('outlet'), r.s('state'), r.s('district'), r.s('ro'), r.s('sales_area'), r.s('ea'), r.s('vol')],
      ], right: {0, 6, 7}),
    ],
  ));
  return doc.save();
}

/// The Raw Data table as a PDF (the rows the screen shows).
Future<Uint8List> rawPdf(J r) async {
  final doc = pw.Document(title: 'HPCL DEF Raw Data');
  final cols = r.list('cols');
  final right = {for (final (i, c) in cols.indexed) if (const {'ea', 'vol', 'invoiceAmount'}.contains(c.s('key'))) i};
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(18),
    header: (c) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(_t('Full transaction data ${r.s('month_label')}'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.Text(_t('${r.s('count_text')}${r.has('more_text') ? ' • ${r.s('more_text')}' : ''} • page ${c.pageNumber} of ${c.pagesCount}'), style: const pw.TextStyle(fontSize: 8, color: _grey)),
      ]),
    ),
    build: (c) => [
      _table([for (final c in cols) c.s('label')], [for (final x in r.list('rows')) x.strings('cells')], right: right, font: cols.length > 14 ? 5.5 : 7),
    ],
  ));
  return doc.save();
}
