import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../core/grouping.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../shared/category_icon.dart';

/// 旅行内的分析视图。分类跳转到同一本账的记录筛选。
class StatsView extends StatefulWidget {
  const StatsView({
    super.key,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
    required this.useMyShare,
    required this.onCategory,
    required this.onReport,
    required this.onCsv,
  });
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;
  final bool useMyShare;
  final ValueChanged<int> onCategory;
  final VoidCallback onReport;
  final VoidCallback onCsv;
  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  int value(Expense e) => widget.useMyShare ? e.myShareMinor : e.totalBaseMinor;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = appColors(context);
    final totals = <int, int>{};
    for (final e in widget.expenses) {
      final cat = widget.categories[e.categoryId];
      final id = cat?.parentId ?? e.categoryId;
      totals[id] = (totals[id] ?? 0) + value(e);
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = widget.expenses.fold<int>(0, (a, e) => a + value(e));
    final groups = groupByDay(widget.expenses);
    final dayValues = [
      for (final g in groups) g.expenses.fold<int>(0, (a, e) => a + value(e)),
    ];
    final maxDay = dayValues.fold<int>(0, (a, b) => a > b ? a : b);
    return ListView(
      key: const PageStorageKey('trip-analysis'),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      children: [
        if (widget.expenses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Text(
              '记下第一笔消费后，就能在这里看到花费分布。',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.ink3),
            ),
          ),
        if (widget.expenses.isNotEmpty) ...[
          Text('花在哪儿', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          for (final entry in sorted)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InkWell(
                key: ValueKey('analysis-category-${entry.key}'),
                onTap: () => widget.onCategory(entry.key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CategoryIcon(
                            category: widget.categories[entry.key],
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.categories[entry.key]?.name ?? '未分类',
                            ),
                          ),
                          Text(
                            formatMoney(entry.value, widget.baseCurrency),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ).tabular,
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.chevron_right, size: 18, color: c.ink3),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: total <= 0 ? 0 : entry.value / total,
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(4),
                              color: c.accent,
                              backgroundColor: c.surface2,
                            ),
                          ),
                          const SizedBox(width: 14),
                          SizedBox(
                            width: 42,
                            child: Text(
                              '${total <= 0 ? 0 : (entry.value * 100 / total).round()}%',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: c.ink3, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text('每日花费', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            '记账日均 ${formatMoney(groups.isEmpty ? 0 : total ~/ groups.length, widget.baseCurrency)}',
            style: TextStyle(color: c.ink3, fontSize: 12),
          ),
          const SizedBox(height: 24),
          Semantics(
            label:
                '每日花费，${groups.length} 个记账日，最高 ${formatMoney(maxDay, widget.baseCurrency)}',
            child: SizedBox(
              height: 160,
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
                        reservedSize: 30,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 ||
                              i >= groups.length ||
                              i % (groups.length / 5).ceil().clamp(1, 9999) !=
                                  0) {
                            return const SizedBox.shrink();
                          }
                          final date = groups[i].localDate;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${date.month}/${date.day}',
                              style: TextStyle(color: c.ink3, fontSize: 12),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                        formatMoney(dayValues[gi], widget.baseCurrency),
                        TextStyle(color: c.ink, fontSize: 12),
                      ),
                      getTooltipColor: (_) => c.surface2,
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < groups.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: dayValues[i].toDouble(),
                            color: dayValues[i] == maxDay
                                ? c.accent
                                : c.accentSoft,
                            width: 16,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Divider(),
          ListTile(
            key: const ValueKey('export-report-button'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.ios_share_outlined),
            title: const Text('分享旅行报告'),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onReport,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.table_view_outlined),
            title: const Text('导出消费明细 CSV'),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onCsv,
          ),
        ],
      ],
    );
  }
}
