import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'models.dart';
import 'money_format.dart';
import 'report_document.dart';
import 'report_template.dart';

Future<Uint8List> buildReportPdf({
  required ReportDocument document,
  required ReportTemplate template,
  required ByteData fontData,
}) async {
  final font = pw.Font.ttf(fontData);
  final palette = _paletteFor(template);
  final pdf = pw.Document(
    title: '${document.tripTitle} · 旅行报告',
    author: '旅账 Travelog',
    creator: '旅账 Travelog',
  );

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 30),
      maxPages: 100,
      theme: pw.ThemeData.withFont(
        base: font,
        bold: font,
        italic: font,
        boldItalic: font,
      ),
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox.shrink()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    document.tripTitle,
                    style: pw.TextStyle(fontSize: 9, color: palette.muted),
                  ),
                  pw.Text(
                    '${template.label} · 分类明细',
                    style: pw.TextStyle(fontSize: 9, color: palette.muted),
                  ),
                ],
              ),
            ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: palette.line, width: .5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '旅账 · 一次旅行，一本独立的账',
              style: pw.TextStyle(fontSize: 8, color: palette.muted),
            ),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: palette.muted),
            ),
          ],
        ),
      ),
      build: (context) => [
        _buildCover(document, template, palette),
        pw.SizedBox(height: 18),
        _buildCategoryOverview(document, palette),
        pw.SizedBox(height: 16),
        pw.Header(
          level: 1,
          text: '全部分类明细',
          textStyle: pw.TextStyle(
            fontSize: 16,
            fontWeight: pw.FontWeight.bold,
            color: palette.ink,
          ),
          decoration: pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: palette.accent, width: 1.2),
            ),
          ),
          margin: const pw.EdgeInsets.only(top: 2, bottom: 10),
        ),
        for (final group in document.categoryGroups) ...[
          _buildExpenseTable(document, group, palette),
          pw.SizedBox(height: 8),
        ],
      ],
    ),
  );

  return pdf.save();
}

pw.Widget _buildCover(
  ReportDocument document,
  ReportTemplate template,
  _PdfPalette palette,
) {
  final destination = document.destination?.trim();
  return pw.Container(
    padding: const pw.EdgeInsets.all(22),
    decoration: pw.BoxDecoration(
      color: palette.hero,
      borderRadius: pw.BorderRadius.circular(10),
      border: pw.Border.all(color: palette.line, width: .6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'TRAVELOG · ${template.label}',
          style: pw.TextStyle(
            fontSize: 9,
            letterSpacing: 1.8,
            color: palette.muted,
          ),
        ),
        pw.SizedBox(height: 9),
        pw.Text(
          document.tripTitle,
          style: pw.TextStyle(
            fontSize: 26,
            fontWeight: pw.FontWeight.bold,
            color: palette.ink,
          ),
        ),
        if (destination != null && destination.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            destination,
            style: pw.TextStyle(fontSize: 10, color: palette.muted),
          ),
        ],
        pw.SizedBox(height: 17),
        pw.Text(
          formatMoney(document.myShareTotalMinor, document.baseCurrency),
          style: pw.TextStyle(
            fontSize: 32,
            fontWeight: pw.FontWeight.bold,
            color: palette.accent,
          ),
        ),
        pw.Text(
          '我的份额  ·  账单总额 ${formatMoney(document.billTotalMinor, document.baseCurrency)}',
          style: pw.TextStyle(fontSize: 9, color: palette.muted),
        ),
        pw.SizedBox(height: 14),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 9),
          decoration: pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: palette.line, width: .6),
              bottom: pw.BorderSide(color: palette.line, width: .6),
            ),
          ),
          child: pw.Row(
            children: [
              _coverMetric('${document.expenseCount}', '账目', palette),
              _coverMetric('${document.dayCount}', '有开销的天数', palette),
              _coverMetric(
                formatMoney(document.dailyAverageMinor, document.baseCurrency),
                '日均',
                palette,
              ),
              _coverMetric(
                formatMoney(
                  document.highestExpenseValueMinor,
                  document.baseCurrency,
                ),
                '最高单笔',
                palette,
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 11),
        pw.Text(
          document.summaryText,
          style: pw.TextStyle(fontSize: 10, color: palette.ink),
        ),
      ],
    ),
  );
}

pw.Widget _coverMetric(String value, String label, _PdfPalette palette) {
  return pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: palette.ink,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(label, style: pw.TextStyle(fontSize: 8, color: palette.muted)),
      ],
    ),
  );
}

pw.Widget _buildCategoryOverview(ReportDocument document, _PdfPalette palette) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        '分类汇总',
        style: pw.TextStyle(
          fontSize: 16,
          fontWeight: pw.FontWeight.bold,
          color: palette.ink,
        ),
      ),
      pw.SizedBox(height: 8),
      if (document.categories.isEmpty)
        pw.Text(
          '暂无可统计的开销',
          style: pw.TextStyle(fontSize: 10, color: palette.muted),
        )
      else
        pw.TableHelper.fromTextArray(
          headers: const ['类别', '我的份额', '占比'],
          data: [
            for (final category in document.categories)
              [
                category.name,
                formatMoney(category.valueMinor, document.baseCurrency),
                '${(category.percent * 100).toStringAsFixed(1)}%',
              ],
          ],
          border: pw.TableBorder(
            horizontalInside: pw.BorderSide(color: palette.line, width: .45),
            bottom: pw.BorderSide(color: palette.line, width: .45),
          ),
          headerDecoration: pw.BoxDecoration(color: palette.tableHeader),
          headerStyle: pw.TextStyle(
            color: palette.ink,
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
          ),
          cellStyle: pw.TextStyle(color: palette.ink, fontSize: 9),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 7,
            vertical: 6,
          ),
          cellAlignments: const {
            1: pw.Alignment.centerRight,
            2: pw.Alignment.centerRight,
          },
          columnWidths: const {
            0: pw.FlexColumnWidth(2.5),
            1: pw.FlexColumnWidth(1.5),
            2: pw.FlexColumnWidth(1),
          },
        ),
    ],
  );
}

pw.Widget _buildExpenseTable(
  ReportDocument document,
  ReportCategoryGroup group,
  _PdfPalette palette,
) {
  final headerStyle = pw.TextStyle(
    color: palette.ink,
    fontSize: 7.5,
    fontWeight: pw.FontWeight.bold,
  );
  final cellStyle = pw.TextStyle(color: palette.ink, fontSize: 7.5);
  pw.Widget cell(
    String text, {
    pw.Alignment alignment = pw.Alignment.topLeft,
    pw.TextStyle? style,
  }) {
    return pw.Container(
      alignment: alignment,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(text, style: style ?? cellStyle),
    );
  }

  return pw.Table(
    border: pw.TableBorder(
      horizontalInside: pw.BorderSide(color: palette.line, width: .35),
      bottom: pw.BorderSide(color: palette.line, width: .45),
    ),
    columnWidths: const {
      0: pw.FlexColumnWidth(1.05),
      1: pw.FlexColumnWidth(2.25),
      2: pw.FlexColumnWidth(1.25),
      3: pw.FlexColumnWidth(1.25),
      4: pw.FlexColumnWidth(1.35),
    },
    children: [
      pw.TableRow(
        decoration: pw.BoxDecoration(color: palette.rowAlternate),
        children: [
          cell(
            group.name,
            style: pw.TextStyle(
              color: palette.ink,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          cell(''),
          cell(''),
          cell(''),
          cell(
            '${group.items.length} 笔 · 我的份额 ${formatMoney(group.myShareTotalMinor, document.baseCurrency)}',
            alignment: pw.Alignment.centerRight,
            style: pw.TextStyle(fontSize: 8, color: palette.muted),
          ),
        ],
      ),
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(color: palette.tableHeader),
        children: [
          cell('当地时间', style: headerStyle),
          cell('分类 / 备注', style: headerStyle),
          cell('原币金额', alignment: pw.Alignment.centerRight, style: headerStyle),
          cell('本币金额', alignment: pw.Alignment.centerRight, style: headerStyle),
          cell('我的份额', alignment: pw.Alignment.centerRight, style: headerStyle),
        ],
      ),
      for (var index = 0; index < group.items.length; index++)
        pw.TableRow(
          decoration: index.isOdd
              ? pw.BoxDecoration(color: palette.rowAlternate)
              : null,
          children: [
            cell(
              DateFormat(
                'MM-dd HH:mm',
              ).format(group.items[index].localOccurredAt),
            ),
            cell(_lineDescription(group.items[index])),
            cell(
              '${formatMinor(group.items[index].originalAmountMinor)} ${group.items[index].originalCurrency}',
              alignment: pw.Alignment.centerRight,
            ),
            cell(
              formatMoney(
                group.items[index].baseAmountMinor,
                document.baseCurrency,
              ),
              alignment: pw.Alignment.centerRight,
            ),
            cell(
              '${formatMoney(group.items[index].myShareMinor, document.baseCurrency)}${_splitSuffix(group.items[index].splitMode)}',
              alignment: pw.Alignment.centerRight,
            ),
          ],
        ),
    ],
  );
}

String _lineDescription(ReportLineItem item) {
  final note = item.note?.trim();
  if (note == null || note.isEmpty) return item.actualCategoryName;
  return '${item.actualCategoryName} · $note';
}

String _splitSuffix(SplitMode mode) => switch (mode) {
  SplitMode.solo => '',
  SplitMode.equal => ' · AA',
  SplitMode.custom => ' · 分摊',
};

class _PdfPalette {
  const _PdfPalette({
    required this.ink,
    required this.muted,
    required this.accent,
    required this.hero,
    required this.line,
    required this.tableHeader,
    required this.rowAlternate,
  });

  final PdfColor ink;
  final PdfColor muted;
  final PdfColor accent;
  final PdfColor hero;
  final PdfColor line;
  final PdfColor tableHeader;
  final PdfColor rowAlternate;
}

_PdfPalette _paletteFor(ReportTemplate template) => switch (template) {
  ReportTemplate.journeyPoster => _PdfPalette(
    ink: PdfColor.fromHex('#2B251F'),
    muted: PdfColor.fromHex('#756D64'),
    accent: PdfColor.fromHex('#B83C0B'),
    hero: PdfColor.fromHex('#F7F0E5'),
    line: PdfColor.fromHex('#D9CFC1'),
    tableHeader: PdfColor.fromHex('#EFE3D3'),
    rowAlternate: PdfColor.fromHex('#FBF8F3'),
  ),
  ReportTemplate.minimalBill => _PdfPalette(
    ink: PdfColor.fromHex('#17181A'),
    muted: PdfColor.fromHex('#6B7280'),
    accent: PdfColor.fromHex('#17181A'),
    hero: PdfColor.fromHex('#FFFFFF'),
    line: PdfColor.fromHex('#D8DADD'),
    tableHeader: PdfColor.fromHex('#F2F3F4'),
    rowAlternate: PdfColor.fromHex('#FAFAFA'),
  ),
  ReportTemplate.socialStory => _PdfPalette(
    ink: PdfColor.fromHex('#F8F2EA'),
    muted: PdfColor.fromHex('#D4C7B8'),
    accent: PdfColor.fromHex('#FF8A55'),
    hero: PdfColor.fromHex('#29221C'),
    line: PdfColor.fromHex('#B8AA9A'),
    tableHeader: PdfColor.fromHex('#3A3028'),
    rowAlternate: PdfColor.fromHex('#332A23'),
  ),
};
