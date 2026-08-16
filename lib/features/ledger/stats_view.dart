/// 统计视图（重制版）：
/// 1. 一句话总结卡（花最多的分类 / 单笔最高 / 最贵一天）
/// 2. 分类占比：环形图 + 全部类别的彩色占比条列表（含 ¥0 类别）
/// 3. 每日趋势：柱状图（标签抽稀、最高一天高亮）
///
/// 口径：默认「我的份额」，可切「账单总额」。
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/grouping.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/stats.dart';
import '../../shared/app_icon.dart';

class StatsView extends StatefulWidget {
  const StatsView({
    super.key,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
    this.tripStart,
    this.tripEnd,
  });

  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;
  final DateTime? tripStart;
  final DateTime? tripEnd;

  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView> {
  bool _useMyShare = true;

  /// 已展开明细的大类别 id 集合。
  final Set<int> _expanded = {};

  int _valueOf(Expense e) => _useMyShare ? e.myShareMinor : e.totalBaseMinor;

  int _dayValue(DayGroup g) => _useMyShare
      ? g.totalMinor
      : g.expenses.fold<int>(0, (a, e) => a + e.totalBaseMinor);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.expenses.isEmpty) {
      return const Center(child: Text('还没有账目，先记一笔吧'));
    }

    final summary = categorySummary(widget.expenses, widget.categories);
    final byCategory = _useMyShare
        ? summary.myShareByCategory
        : summary.totalByCategory;
    final total = _useMyShare ? summary.myShareTotal : summary.totalBaseTotal;

    // 只显示有金额的大类别（金额为 0 的不显示），按金额降序
    final entries = [
      for (final c in widget.categories.values)
        if (c.parentId == null && (byCategory[c.id] ?? 0) > 0)
          MapEntry(c.id, byCategory[c.id]!),
    ]..sort((a, b) => b.value.compareTo(a.value));

    final groups = groupByDay(widget.expenses);
    DayGroup? maxDay;
    var maxDayValue = 0;
    for (final g in groups) {
      final v = _dayValue(g);
      if (maxDay == null || v > maxDayValue) {
        maxDay = g;
        maxDayValue = v;
      }
    }

    final maxExpense =
        widget.expenses.reduce((a, b) => _valueOf(a) >= _valueOf(b) ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _SummaryCard(
          topCategory: entries.isEmpty
              ? null
              : (widget.categories[entries.first.key], entries.first.value),
          total: total,
          baseCurrency: widget.baseCurrency,
          maxExpense: maxExpense,
          maxDay: maxDay,
          maxDayValue: maxDayValue,
          useMyShare: _useMyShare,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text('分类占比',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 12),
                ),
              ),
              segments: const [
                ButtonSegment(value: true, label: Text('我的份额')),
                ButtonSegment(value: false, label: Text('账单总额')),
              ],
              selected: {_useMyShare},
              onSelectionChanged: (s) =>
                  setState(() => _useMyShare = s.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 56,
                  sections: [
                    for (final e in entries)
                      PieChartSectionData(
                        value: e.value.toDouble(),
                        color: _categoryColor(widget.categories[e.key]),
                        radius: 56,
                        title: e.value * 100 / total >= 6
                            ? '${(e.value * 100 / total).toStringAsFixed(0)}%'
                            : '',
                        titleStyle: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
              // 环形中心：总金额
              IgnorePointer(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatMoney(total, widget.baseCurrency),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _useMyShare ? '我的份额' : '账单总额',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 只显示有金额的分类（¥0 隐藏）；点击展开小类别明细
        for (final e in entries)
          _CategoryBlock(
            category: widget.categories[e.key],
            value: e.value,
            total: total,
            baseCurrency: widget.baseCurrency,
            expanded: _expanded.contains(e.key),
            onToggle: () => setState(() {
              if (!_expanded.remove(e.key)) _expanded.add(e.key);
            }),
            children: _drilldownChildren(e.key),
          ),
        const SizedBox(height: 24),
        Text('每日趋势',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SizedBox(
          height: 170,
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
                    reservedSize: 24,
                    // 标签抽稀：最多约 6 个，避免挤成一团
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= groups.length) {
                        return const SizedBox.shrink();
                      }
                      final step = (groups.length / 6).ceil().clamp(1, 999);
                      if (i % step != 0 && i != groups.length - 1) {
                        return const SizedBox.shrink();
                      }
                      final d = groups[i].localDate;
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${d.month}/${d.day}',
                          style: const TextStyle(fontSize: 10),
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
                        toY: _dayValue(groups[i]).toDouble(),
                        // 金额最高的一天高亮，其余弱化
                        color: groups[i] == maxDay
                            ? theme.colorScheme.primary
                            : theme.colorScheme.primary
                                .withValues(alpha: 0.3),
                        width: 14,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Color _categoryColor(Category? c) {
    if (c == null || c.color.isEmpty) return Colors.blueGrey;
    var s = c.color.replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF607D8B);
  }

  /// 大类别展开后的明细：
  /// 1. 小类别合计行（金额为 0 的小类别不显示，金额降序）
  /// 2. 没记小类别的账目每笔一行：标题用备注，没备注用大类别名
  List<Widget> _drilldownChildren(int topId) {
    final top = widget.categories[topId];
    final subTotals = <int, int>{};
    final direct = <Expense>[];

    for (final exp in widget.expenses) {
      final cat = widget.categories[exp.categoryId];
      if (cat == null) continue;
      if (cat.parentId == topId) {
        subTotals[cat.id] = (subTotals[cat.id] ?? 0) + _valueOf(exp);
      } else if (exp.categoryId == topId) {
        direct.add(exp);
      }
    }

    final subs = [
      for (final c in widget.categories.values)
        if (c.parentId == topId && (subTotals[c.id] ?? 0) > 0)
          MapEntry(c, subTotals[c.id]!),
    ]..sort((a, b) {
        final byValue = b.value.compareTo(a.value);
        return byValue != 0
            ? byValue
            : a.key.orderIndex.compareTo(b.key.orderIndex);
      });

    direct.sort((a, b) => _valueOf(b).compareTo(_valueOf(a)));

    return [
      for (final e in subs)
        _SubRow(
          icon: e.key.icon,
          title: e.key.name,
          value: e.value,
          baseCurrency: widget.baseCurrency,
        ),
      for (final exp in direct)
        if (_valueOf(exp) > 0)
          _SubRow(
            icon: top?.icon ?? '📦',
            title: (exp.note?.isNotEmpty == true)
                ? exp.note!
                : top?.name ?? '未分类',
            value: _valueOf(exp),
            baseCurrency: widget.baseCurrency,
          ),
    ];
  }
}

/// 一句话总结卡：花最多 / 单笔最高 / 最贵一天。
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.topCategory,
    required this.total,
    required this.baseCurrency,
    required this.maxExpense,
    required this.maxDay,
    required this.maxDayValue,
    required this.useMyShare,
  });

  final (Category?, int)? topCategory;
  final int total;
  final String baseCurrency;
  final Expense maxExpense;
  final DayGroup? maxDay;
  final int maxDayValue;
  final bool useMyShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = topCategory;
    final topName = top?.$1?.name ?? '未分类';
    final topValue = top?.$2 ?? 0;
    final topPct = total > 0 ? (topValue * 100 / total).toStringAsFixed(0) : '0';
    final maxNote = maxExpense.note?.isNotEmpty == true ? maxExpense.note! : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _HighlightRow(
            icon: Icons.emoji_events_outlined,
            color: theme.colorScheme.primary,
            label: '花最多',
            value: '「$topName」${formatMoney(topValue, baseCurrency)} · 占 $topPct%',
          ),
          const Divider(height: 16),
          _HighlightRow(
            icon: Icons.bolt_outlined,
            color: const Color(0xFFF59E0B),
            label: '单笔最高',
            value: maxNote.isEmpty
                ? formatMoney(_v(maxExpense), baseCurrency)
                : '${formatMoney(_v(maxExpense), baseCurrency)}（$maxNote）',
          ),
          if (maxDay != null) ...[
            const Divider(height: 16),
            _HighlightRow(
              icon: Icons.calendar_today_outlined,
              color: const Color(0xFFEC4899),
              label: '最贵一天',
              value: '${maxDay!.localDate.month}月${maxDay!.localDate.day}日 '
                  '${formatMoney(maxDayValue, baseCurrency)}',
            ),
          ],
        ],
      ),
    );
  }

  int _v(Expense e) => useMyShare ? e.myShareMinor : e.totalBaseMinor;
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// 分类占比行：图标 + 名称 + 彩色占比条 + 金额；点击展开小类别明细。
class _CategoryBlock extends StatelessWidget {
  const _CategoryBlock({
    required this.category,
    required this.value,
    required this.total,
    required this.baseCurrency,
    required this.expanded,
    required this.onToggle,
    required this.children,
  });

  final Category? category;
  final int value;
  final int total;
  final String baseCurrency;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final color = category == null || category!.color.isEmpty
        ? Colors.blueGrey
        : _hexColor(category!.color);
    final pct = total > 0 ? (value * 100 / total).toStringAsFixed(0) : '0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: Row(
              children: [
                AppIcon(emoji: category?.icon ?? '📦', size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              category?.name ?? '未分类',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            formatMoney(value, baseCurrency),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: total > 0 ? value / total : 0,
                                minHeight: 6,
                                color: color,
                                backgroundColor: Colors.grey.shade200,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '$pct%',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: Colors.grey.shade500,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(left: 30, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
      ],
    );
  }

  Color _hexColor(String hex) {
    var s = hex.replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF607D8B);
  }
}

/// 展开明细行：小类别合计 / 无小类别账目（备注或大类别名兜底）。
class _SubRow extends StatelessWidget {
  const _SubRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.baseCurrency,
  });

  final String icon;
  final String title;
  final int value;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          AppIcon(emoji: icon, size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(value, baseCurrency),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
