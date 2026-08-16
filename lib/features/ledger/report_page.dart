/// 旅行花费报告：预览 + 长图导出分享（F8）。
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
    final boundary = _reportKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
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
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: '我的旅行花费报告',
      );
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
                    child: _ReportContent(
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

/// 报告内容（固定宽度白底，导出即为长图）。
class _ReportContent extends StatelessWidget {
  const _ReportContent({
    required this.trip,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
  });

  final Trip trip;
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;

  static const _accent = Color(0xFF00897B);

  @override
  Widget build(BuildContext context) {
    final total =
        expenses.fold<int>(0, (sum, e) => sum + e.myShareMinor);
    final summary = categorySummary(expenses, categories);
    final groups = groupByDay(expenses);
    final top5 = [...expenses]
      ..sort((a, b) => b.myShareMinor.compareTo(a.myShareMinor));

    return Container(
      width: 360,
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 头图
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_accent, Color(0xFF4DB6AC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '旅账 · 旅行花费报告',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  trip.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  formatMoney(total, baseCurrency),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '总花费（我的份额）',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 概览小卡
                Row(
                  children: [
                    _StatBox(label: '笔数', value: '${expenses.length}'),
                    const SizedBox(width: 8),
                    _StatBox(
                      label: '日均',
                      value: groups.isEmpty
                          ? '-'
                          : formatMoney(total ~/ groups.length,
                              baseCurrency),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionTitle('分类占比'),
                SizedBox(
                  height: 200,
                  child: summary.myShareTotal == 0
                      ? const Center(child: Text('暂无数据'))
                      : PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 44,
                            sections: [
                              for (final e
                                  in summary.myShareByCategory.entries)
                                PieChartSectionData(
                                  value: e.value.toDouble(),
                                  color: _categoryColor(categories[e.key]),
                                  title:
                                      '${(e.value * 100 / summary.myShareTotal).toStringAsFixed(0)}%',
                                  radius: 48,
                                  titleStyle: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
                // 图例
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (final e in summary.myShareByCategory.entries)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _categoryColor(categories[e.key]),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${categories[e.key]?.name ?? '未分类'} '
                            '${formatMoney(e.value, baseCurrency)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionTitle('每日趋势'),
                SizedBox(
                  height: 150,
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
                const SizedBox(height: 16),
                const _SectionTitle('单笔 Top 5'),
                for (final e in top5.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        AppIcon(
                          emoji: categories[e.categoryId]?.icon ?? '📦',
                          size: 16,
                        ),
                        const SizedBox(width: 8),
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
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (top5.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('暂无账目', style: TextStyle(fontSize: 13)),
                  ),
              ],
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

  Color _categoryColor(Category? c) {
    if (c == null || c.color.isEmpty) return Colors.blueGrey;
    var s = c.color.replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF607D8B);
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
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F8F6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _ReportContent._accent,
                )),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
