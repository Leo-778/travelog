/// 旅行花费报告：纯排版长图（导出即为分享图）+ 保存/分享。
/// 设计：白底 + 等宽读数 + 橙色总额，无渐变无装饰。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/grouping.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/stats.dart';
import '../../shared/app_icon.dart';

class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key, required this.tripId});

  final int tripId;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  final _reportKey = GlobalKey();
  bool _exporting = false;

  Future<void> _share() async {
    final boundary =
        _reportKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    setState(() => _exporting = true);
    try {
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}travelog-report-${widget.tripId}.png',
      );
      await file.writeAsBytes(data!.buffer.asUint8List());
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], text: '我的旅行花费报告');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final expensesAsync = ref.watch(expensesProvider(widget.tripId));
    final categoriesAsync = ref.watch(categoriesProvider);

    final trip = tripAsync.valueOrNull;
    final expenses = expensesAsync.valueOrNull ?? const <Expense>[];
    final categories = {
      for (final c in categoriesAsync.valueOrNull ?? const <Category>[])
        c.id: c,
    };
    final baseCurrency = ref.watch(defaultCurrencyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('旅行报告')),
      body: trip == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  RepaintBoundary(
                    key: _reportKey,
                    child: ReportContent(
                      trip: trip,
                      expenses: expenses,
                      categories: categories,
                      baseCurrency: baseCurrency,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _exporting || expenses.isEmpty ? null : _share,
                    icon: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share),
                    label: const Text('保存 / 分享长图'),
                  ),
                  if (expenses.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('还没有账目，先去记几笔吧'),
                    ),
                ],
              ),
            ),
    );
  }
}

/// 报告内容（固定宽度白底，导出即为长图；不受深色主题影响）。
class ReportContent extends StatelessWidget {
  const ReportContent({
    super.key,
    required this.trip,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
    this.width = 360,
  });

  final Trip trip;
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;
  final double width;

  static const _ink = Color(0xFF17181A);
  static const _ink3 = Color(0xFF6B7280);
  static const _line = Color(0xFFE4E6E8);
  static const _accent = Color(0xFFC2410C);

  @override
  Widget build(BuildContext context) {
    final total = expenses.fold<int>(0, (sum, e) => sum + e.myShareMinor);
    final summary = categorySummary(expenses, categories);
    final groups = groupByDay(expenses);
    final top5 = [...expenses]
      ..sort((a, b) => b.myShareMinor.compareTo(a.myShareMinor));

    final entries = [for (final e in summary.myShareByCategory.entries) e]
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      width: width,
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 头：眉标 + 旅行名 + 总额读数
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '旅账 · TRAVELOG',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 2.5,
                    color: _ink3.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  trip.title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  formatMoney(total, baseCurrency),
                  style: const TextStyle(
                    color: _accent,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ).tabular,
                ),
                const SizedBox(height: 2),
                Text(
                  '总花费（我的份额） · ${groups.length} 天 · ${expenses.length} 笔',
                  style: const TextStyle(fontSize: 11, color: _ink3),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _line),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SectionTitle('分类占比'),
                if (summary.myShareTotal == 0 || entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text('暂无数据', style: TextStyle(fontSize: 13)),
                    ),
                  )
                else ...[
                  SizedBox(
                    height: 160,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: [
                          for (final e in entries)
                            PieChartSectionData(
                              value: e.value.toDouble(),
                              color: mutedCategory(
                                colorFromHex(categories[e.key]?.color ?? ''),
                              ),
                              title:
                                  '${(e.value * 100 / summary.myShareTotal).toStringAsFixed(0)}%',
                              radius: 44,
                              titleStyle: const TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 图例：色点 + 名称 + 金额
                  Wrap(
                    spacing: 14,
                    runSpacing: 7,
                    children: [
                      for (final e in entries)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: mutedCategory(
                                  colorFromHex(categories[e.key]?.color ?? ''),
                                ),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${categories[e.key]?.name ?? '未分类'} '
                              '${formatMoney(e.value, baseCurrency)}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                const _SectionTitle('每日趋势'),
                SizedBox(
                  height: 120,
                  child: BarChart(
                    BarChartData(
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 22,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= groups.length) {
                                return const SizedBox.shrink();
                              }
                              final step = (groups.length / 8).ceil().clamp(
                                1,
                                999,
                              );
                              if (i % step != 0 && i != groups.length - 1) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  _shortLabel(groups[i]),
                                  style: const TextStyle(fontSize: 9),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < groups.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: groups[i].totalMinor.toDouble(),
                                color: _accent,
                                width: 12,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionTitle('单笔 Top 5'),
                if (top5.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('暂无账目', style: TextStyle(fontSize: 13)),
                  )
                else
                  for (final e in top5.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          AppIcon(
                            emoji: categories[e.categoryId]?.icon ?? '📦',
                            size: 15,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.note?.isNotEmpty == true
                                  ? e.note!
                                  : categories[e.categoryId]?.name ?? '未分类',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            formatMoney(e.myShareMinor, baseCurrency),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ).tabular,
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const Divider(height: 1, color: _line),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '旅账 · 一次旅行，一本独立的账',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.5,
                color: _ink3.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortLabel(DayGroup group) {
    final label = group.label;
    if (label == null) return '${group.localDate.month}.${group.localDate.day}';
    if (label == '出发前') return '前';
    if (label == '返程后') return '后';
    return label.replaceFirst('Day ', 'D');
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: ReportContent._ink,
        ),
      ),
    );
  }
}
