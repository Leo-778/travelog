/// 三种旅行报告模板，以及图片 / A4 PDF 双格式导出。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/report_document.dart';
import '../../core/report_pdf.dart';
import '../../core/report_template.dart';
import '../../prefs_stub.dart' if (dart.library.html) '../../prefs_web.dart';
import '../../shared/app_icon.dart';
import '../../ui/foundation/travel_tokens.dart';

const _reportTemplatePreferenceKey = 'report_template';

class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key, required this.tripId});

  final int tripId;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  final _reportKey = GlobalKey();
  ReportTemplate _template = ReportTemplate.journeyPoster;
  _ExportKind? _exporting;

  @override
  void initState() {
    super.initState();
    _restoreTemplate();
  }

  Future<void> _restoreTemplate() async {
    final stored = await readString(_reportTemplatePreferenceKey);
    if (!mounted) return;
    setState(() => _template = ReportTemplateDetails.fromStorage(stored));
  }

  void _selectTemplate(ReportTemplate template) {
    if (_template == template) return;
    setState(() => _template = template);
    writeString(_reportTemplatePreferenceKey, template.storageKey);
  }

  Future<void> _shareImage(ReportDocument document) async {
    if (_exporting != null) return;
    setState(() => _exporting = _ExportKind.image);
    try {
      final boundary =
          _reportKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('报告预览尚未完成');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('无法生成图片数据');
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}${_safeFileName(document.tripTitle)}-${_template.storageKey}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], text: '${document.tripTitle} · 旅行花费报告');
    } catch (error) {
      _showExportError('图片导出失败，请重试', error);
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  Future<void> _sharePdf(ReportDocument document) async {
    if (_exporting != null) return;
    setState(() => _exporting = _ExportKind.pdf);
    try {
      final fontData = await rootBundle.load(
        'assets/fonts/NotoSansSC-Variable.ttf',
      );
      final bytes = await buildReportPdf(
        document: document,
        template: _template,
        fontData: fontData,
      );
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}${_safeFileName(document.tripTitle)}-${_template.storageKey}.pdf',
      );
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'application/pdf'),
      ], text: '${document.tripTitle} · 完整旅行账单');
    } catch (error) {
      _showExportError('PDF 导出失败，请重试', error);
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  void _showExportError(String message, Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$message（$error）')));
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final expensesAsync = ref.watch(expensesProvider(widget.tripId));
    final categoriesAsync = ref.watch(categoriesProvider);
    final baseCurrency = ref.watch(defaultCurrencyProvider);
    final colors = appColors(context);

    final trip = tripAsync.valueOrNull;
    final expenses = expensesAsync.valueOrNull ?? const <Expense>[];
    final categories = {
      for (final category in categoriesAsync.valueOrNull ?? const <Category>[])
        category.id: category,
    };
    final document = trip == null
        ? null
        : buildReportDocument(
            trip: trip,
            expenses: expenses,
            categories: categories,
            baseCurrency: baseCurrency,
          );

    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            _ReportTopBar(
              title: '旅行报告',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: document == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        TravelSpacing.md,
                        TravelSpacing.sm,
                        TravelSpacing.md,
                        TravelSpacing.xxl,
                      ),
                      children: [
                        Text(
                          '选择你的版面',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: TravelSpacing.xxs),
                        Text(
                          '同一份完整数据，换一种讲述方式。上次选择会自动保留。',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: colors.ink3),
                        ),
                        const SizedBox(height: TravelSpacing.md),
                        _TemplateSelector(
                          selected: _template,
                          onSelected: _selectTemplate,
                        ),
                        const SizedBox(height: TravelSpacing.lg),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final previewWidth = constraints.maxWidth.clamp(
                              0.0,
                              380.0,
                            );
                            return Center(
                              child: RepaintBoundary(
                                key: _reportKey,
                                child: ReportContent(
                                  summary: document.imageSummary,
                                  template: _template,
                                  width: previewWidth,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: TravelSpacing.md),
                        _ExportNote(categoryCount: document.categories.length),
                        const SizedBox(height: TravelSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: _ExportButton(
                                icon: Icons.image_outlined,
                                label: '导出图片',
                                detail: '单张汇总图',
                                busy: _exporting == _ExportKind.image,
                                enabled:
                                    document.expenseCount > 0 &&
                                    _exporting == null,
                                onTap: () => _shareImage(document),
                              ),
                            ),
                            const SizedBox(width: TravelSpacing.sm),
                            Expanded(
                              child: _ExportButton(
                                icon: Icons.picture_as_pdf_outlined,
                                label: '导出 PDF',
                                detail: 'A4 完整明细',
                                busy: _exporting == _ExportKind.pdf,
                                enabled:
                                    document.expenseCount > 0 &&
                                    _exporting == null,
                                onTap: () => _sharePdf(document),
                              ),
                            ),
                          ],
                        ),
                        if (document.expenseCount == 0)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: TravelSpacing.sm,
                            ),
                            child: Text(
                              '还没有账目，记下第一笔后即可导出。',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.ink3),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ExportKind { image, pdf }

String _safeFileName(String value) {
  final safe = value.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
  return safe.isEmpty ? '旅行报告' : safe;
}

class _ReportTopBar extends StatelessWidget {
  const _ReportTopBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          const SizedBox(width: TravelSpacing.xs),
          Semantics(
            button: true,
            label: '返回',
            child: InkResponse(
              onTap: onBack,
              radius: 24,
              child: SizedBox(
                width: TravelTouch.minimum,
                height: TravelTouch.minimum,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 19,
                  color: colors.ink,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: TravelTouch.minimum + TravelSpacing.xs),
        ],
      ),
    );
  }
}

class _TemplateSelector extends StatelessWidget {
  const _TemplateSelector({required this.selected, required this.onSelected});

  final ReportTemplate selected;
  final ValueChanged<ReportTemplate> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Container(
      padding: const EdgeInsets.all(TravelSpacing.xxs),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(TravelRadii.tile),
      ),
      child: Row(
        children: [
          for (final template in ReportTemplate.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: template == selected,
                child: InkWell(
                  key: ValueKey('report-template-${template.storageKey}'),
                  borderRadius: BorderRadius.circular(TravelRadii.control),
                  onTap: () => onSelected(template),
                  child: AnimatedContainer(
                    duration: TravelMotion.control,
                    constraints: const BoxConstraints(
                      minHeight: TravelTouch.minimum,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: TravelSpacing.xxs,
                      vertical: TravelSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: template == selected
                          ? colors.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(TravelRadii.control),
                      boxShadow: template == selected
                          ? [
                              BoxShadow(
                                color: colors.ink.withValues(alpha: .07),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      template.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: template == selected ? colors.ink : colors.ink3,
                        fontWeight: template == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExportNote extends StatelessWidget {
  const _ExportNote({required this.categoryCount});

  final int categoryCount;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Container(
      padding: const EdgeInsets.all(TravelSpacing.sm),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(TravelRadii.tile),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: colors.accent),
          const SizedBox(width: TravelSpacing.xs),
          Expanded(
            child: Text(
              '图片保留全部 $categoryCount 个非零类别，不含逐笔明细；PDF 会自动分页并收录每一笔账。',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.ink2, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({
    required this.icon,
    required this.label,
    required this.detail,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String detail;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Opacity(
      opacity: enabled || busy ? 1 : .45,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: Material(
          color: colors.ink,
          borderRadius: BorderRadius.circular(TravelRadii.tile),
          child: InkWell(
            borderRadius: BorderRadius.circular(TravelRadii.tile),
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 66),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: TravelSpacing.sm,
                  vertical: TravelSpacing.xs,
                ),
                child: Row(
                  children: [
                    if (busy)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.paper,
                        ),
                      )
                    else
                      Icon(icon, size: 21, color: colors.paper),
                    const SizedBox(width: TravelSpacing.xs),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            busy ? '正在生成' : label,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: colors.paper,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            detail,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: colors.paper.withValues(alpha: .68),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 图片报告只接收 [ReportImageSummary]，因此无法意外展示逐笔账目。
class ReportContent extends StatelessWidget {
  const ReportContent({
    super.key,
    required this.summary,
    required this.template,
    this.width = 360,
  });

  final ReportImageSummary summary;
  final ReportTemplate template;
  final double width;

  @override
  Widget build(BuildContext context) {
    final palette = _ReportPalette.forTemplate(template);
    final content = switch (template) {
      ReportTemplate.journeyPoster => _buildPoster(context, palette),
      ReportTemplate.minimalBill => _buildBill(context, palette),
      ReportTemplate.socialStory => _buildStory(context, palette),
    };
    return Container(
      width: width,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(TravelRadii.panel),
      ),
      child: DefaultTextStyle(
        style: TextStyle(color: palette.ink, fontFamily: null),
        child: content,
      ),
    );
  }

  Widget _buildPoster(BuildContext context, _ReportPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Eyebrow('TRAVELOG · JOURNEY EDITION', color: palette.muted),
              const SizedBox(height: 12),
              Text(
                summary.tripTitle,
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 27,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.6,
                ),
              ),
              if (summary.destination?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 5),
                Text(
                  summary.destination!.trim(),
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                formatMoney(summary.myShareTotalMinor, summary.baseCurrency),
                style: TextStyle(
                  color: palette.accent,
                  fontSize: 39,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ).tabular,
              ),
              const SizedBox(height: 5),
              Text(
                '总花费（我的份额） · ${summary.dayCount} 天 · ${summary.expenseCount} 笔',
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ],
          ),
        ),
        Container(
          color: palette.accent,
          padding: const EdgeInsets.fromLTRB(22, 13, 22, 14),
          child: Text(
            summary.summaryText,
            style: TextStyle(
              color: palette.onAccent,
              fontSize: 14,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 19, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MetricStrip(summary: summary, palette: palette),
              const SizedBox(height: 20),
              _SectionHeading('每一类开销', palette: palette),
              const SizedBox(height: 10),
              _CategorySummaryGrid(summary: summary, palette: palette),
              if (summary.days.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeading('旅途节奏', palette: palette),
                const SizedBox(height: 9),
                _TrendStrip(summary: summary, palette: palette),
              ],
              const SizedBox(height: 20),
              _ReportFooter(palette: palette),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBill(BuildContext context, _ReportPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _Eyebrow('TRAVELOG / EXPENSE NOTE', color: palette.ink),
              ),
              Text(
                DateFormat('yyyy.MM').format(DateTime.now()),
                style: TextStyle(fontSize: 10, color: palette.muted).tabular,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            summary.tripTitle,
            style: TextStyle(
              color: palette.ink,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.expenseCount} 笔账目 / ${summary.dayCount} 个有开销的日子',
            style: TextStyle(fontSize: 11, color: palette.muted),
          ),
          const SizedBox(height: 18),
          Container(height: 2, color: palette.ink),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  '总花费（我的份额）',
                  style: TextStyle(fontSize: 12, color: palette.muted),
                ),
              ),
              Text(
                formatMoney(summary.myShareTotalMinor, summary.baseCurrency),
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 29,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ).tabular,
              ),
            ],
          ),
          const SizedBox(height: 13),
          Container(height: 1, color: palette.line),
          const SizedBox(height: 14),
          _CategorySummaryGrid(
            summary: summary,
            palette: palette,
            receiptMode: true,
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: palette.ink),
          const SizedBox(height: 13),
          _MetricStrip(summary: summary, palette: palette),
          const SizedBox(height: 18),
          Text(
            summary.summaryText,
            style: TextStyle(
              color: palette.ink,
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (summary.days.isNotEmpty) ...[
            const SizedBox(height: 15),
            _TrendStrip(summary: summary, palette: palette),
          ],
          const SizedBox(height: 18),
          _ReportFooter(palette: palette),
        ],
      ),
    );
  }

  Widget _buildStory(BuildContext context, _ReportPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Eyebrow('MY TRIP IN NUMBERS', color: palette.accent),
          const SizedBox(height: 19),
          Text(
            summary.tripTitle,
            style: TextStyle(
              color: palette.ink,
              fontSize: 29,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(height: 19),
          Text(
            formatMoney(summary.myShareTotalMinor, summary.baseCurrency),
            style: TextStyle(
              color: palette.ink,
              fontSize: 42,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
            ).tabular,
          ),
          const SizedBox(height: 5),
          Text(
            '总花费（我的份额）',
            style: TextStyle(fontSize: 11, color: palette.muted),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.line),
            ),
            child: Text(
              summary.summaryText,
              style: TextStyle(
                color: palette.ink,
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 18),
          _MetricStrip(summary: summary, palette: palette),
          const SizedBox(height: 21),
          _SectionHeading('SPENDING MAP', palette: palette),
          const SizedBox(height: 10),
          _CategorySummaryGrid(summary: summary, palette: palette),
          if (summary.days.isNotEmpty) ...[
            const SizedBox(height: 20),
            _TrendStrip(summary: summary, palette: palette),
          ],
          const SizedBox(height: 21),
          _ReportFooter(palette: palette),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 9.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.8,
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text, {required this.palette});

  final String text;
  final _ReportPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 18, height: 3, color: palette.accent),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            color: palette.ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: .4,
          ),
        ),
      ],
    );
  }
}

class _MetricStrip extends StatelessWidget {
  const _MetricStrip({required this.summary, required this.palette});

  final ReportImageSummary summary;
  final _ReportPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Metric(
          label: '日均',
          value: formatMoney(summary.dailyAverageMinor, summary.baseCurrency),
          palette: palette,
        ),
        _Metric(
          label: '最高单笔',
          value: formatMoney(
            summary.highestExpenseValueMinor,
            summary.baseCurrency,
          ),
          palette: palette,
        ),
        _Metric(
          label: '账单总额',
          value: formatMoney(summary.billTotalMinor, summary.baseCurrency),
          palette: palette,
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final _ReportPalette palette;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 9, color: palette.muted)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: TextStyle(
              color: palette.ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ).tabular,
          ),
        ],
      ),
    );
  }
}

class _CategorySummaryGrid extends StatelessWidget {
  const _CategorySummaryGrid({
    required this.summary,
    required this.palette,
    this.receiptMode = false,
  });

  final ReportImageSummary summary;
  final _ReportPalette palette;
  final bool receiptMode;

  @override
  Widget build(BuildContext context) {
    if (summary.categories.isEmpty) {
      return Text(
        '暂无分类数据',
        style: TextStyle(fontSize: 11, color: palette.muted),
      );
    }
    final compactColumns = summary.categories.length > 6;
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = compactColumns
            ? (constraints.maxWidth - 10) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: receiptMode ? 0 : 7,
          children: [
            for (final category in summary.categories)
              SizedBox(
                width: itemWidth,
                child: _CategorySummaryRow(
                  category: category,
                  currency: summary.baseCurrency,
                  palette: palette,
                  receiptMode: receiptMode,
                  showBar: !compactColumns && !receiptMode,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategorySummaryRow extends StatelessWidget {
  const _CategorySummaryRow({
    required this.category,
    required this.currency,
    required this.palette,
    required this.receiptMode,
    required this.showBar,
  });

  final ReportCategorySummary category;
  final String currency;
  final _ReportPalette palette;
  final bool receiptMode;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    final categoryColor = mutedCategory(colorFromHex(category.color));
    return Container(
      padding: EdgeInsets.symmetric(vertical: receiptMode ? 7 : 4),
      decoration: receiptMode
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.line)),
            )
          : null,
      child: Column(
        children: [
          Row(
            children: [
              if (!receiptMode) ...[
                AppIcon(emoji: category.icon, size: 15),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                formatMoney(category.valueMinor, currency),
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ).tabular,
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 31,
                child: Text(
                  '${(category.percent * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 9, color: palette.muted).tabular,
                ),
              ),
            ],
          ),
          if (showBar) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: category.percent.clamp(0, 1),
                minHeight: 3,
                backgroundColor: palette.line,
                valueColor: AlwaysStoppedAnimation(categoryColor),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendStrip extends StatelessWidget {
  const _TrendStrip({required this.summary, required this.palette});

  final ReportImageSummary summary;
  final _ReportPalette palette;

  @override
  Widget build(BuildContext context) {
    final maxValue = summary.days.fold<int>(
      1,
      (value, day) => day.valueMinor > value ? day.valueMinor : value,
    );
    return Column(
      children: [
        SizedBox(
          height: 54,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in summary.days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: .7),
                    child: FractionallySizedBox(
                      heightFactor: (day.valueMinor / maxValue).clamp(.05, 1),
                      alignment: Alignment.bottomCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat('M.d').format(summary.days.first.date),
              style: TextStyle(fontSize: 8.5, color: palette.muted).tabular,
            ),
            Text(
              '${summary.days.length} 天消费趋势',
              style: TextStyle(fontSize: 8.5, color: palette.muted),
            ),
            Text(
              DateFormat('M.d').format(summary.days.last.date),
              style: TextStyle(fontSize: 8.5, color: palette.muted).tabular,
            ),
          ],
        ),
      ],
    );
  }
}

class _ReportFooter extends StatelessWidget {
  const _ReportFooter({required this.palette});

  final _ReportPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: palette.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Text(
            '旅账 · 一次旅行，一本独立的账',
            style: TextStyle(
              color: palette.muted,
              fontSize: 8.5,
              letterSpacing: .8,
            ),
          ),
        ),
        Expanded(child: Container(height: 1, color: palette.line)),
      ],
    );
  }
}

class _ReportPalette {
  const _ReportPalette({
    required this.background,
    required this.panel,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
  });

  final Color background;
  final Color panel;
  final Color ink;
  final Color muted;
  final Color line;
  final Color accent;
  final Color onAccent;

  static _ReportPalette forTemplate(ReportTemplate template) =>
      switch (template) {
        ReportTemplate.journeyPoster => const _ReportPalette(
          background: Color(0xFFF7F0E5),
          panel: Color(0xFFFFFAF2),
          ink: Color(0xFF2B251F),
          muted: Color(0xFF756D64),
          line: Color(0xFFD9CFC1),
          accent: Color(0xFFB83C0B),
          onAccent: Color(0xFFFFF8F0),
        ),
        ReportTemplate.minimalBill => const _ReportPalette(
          background: Color(0xFFFFFFFF),
          panel: Color(0xFFF5F5F3),
          ink: Color(0xFF17181A),
          muted: Color(0xFF6B7280),
          line: Color(0xFFD8DADD),
          accent: Color(0xFF17181A),
          onAccent: Color(0xFFFFFFFF),
        ),
        ReportTemplate.socialStory => const _ReportPalette(
          background: Color(0xFF211B17),
          panel: Color(0xFF2D251F),
          ink: Color(0xFFF8F2EA),
          muted: Color(0xFFC7B9AA),
          line: Color(0xFF4E4035),
          accent: Color(0xFFFF8A55),
          onAccent: Color(0xFF211B17),
        ),
      };
}
