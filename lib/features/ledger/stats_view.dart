/// 统计视图（重制版）：
/// 1. 一句话总结卡（单强调色：只"花最多"用橙）
/// 2. 分类占比：环形图 + 治理后数据色占比条列表（含 ¥0 类别）
/// 3. 每日趋势：柱状图（灰色基调，最高一天橙色高亮）
///
/// 口径：默认「我的份额」，可切「账单总额」。
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/grouping.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/stats.dart';
import '../../shared/app_icon.dart';
import '../../ui/foundation/travel_tokens.dart';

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
    final c = appColors(context);
    if (widget.expenses.isEmpty) {
      return Center(
        child: Text('还没有账目，先记一笔吧', style: TextStyle(color: c.ink3)),
      );
    }

    final summary = categorySummary(widget.expenses, widget.categories);
    final snapshot = buildInsightSnapshot(
      expenses: widget.expenses,
      categories: widget.categories,
      scope: _useMyShare ? InsightScope.myShare : InsightScope.billTotal,
    );
    final total = _useMyShare ? summary.myShareTotal : summary.totalBaseTotal;

    final entries = [
      for (final category in snapshot.categories)
        MapEntry(category.categoryId, category.valueMinor),
    ];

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

    final maxExpense = snapshot.highestExpense!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        _InsightConclusion(text: snapshot.summaryText),
        const SizedBox(height: 12),
        _InsightMetrics(
          highestExpense: snapshot.highestExpenseValueMinor,
          highestDay: snapshot.highestDay?.valueMinor ?? 0,
          dailyAverage: snapshot.dailyAverageMinor,
          baseCurrency: widget.baseCurrency,
        ),
        const SizedBox(height: 16),
        _SummaryCard(
          topCategory: entries.isEmpty
              ? null
              : (entries.first.key == null
                    ? null
                    : (
                        widget.categories[entries.first.key],
                        entries.first.value,
                      )),
          total: total,
          baseCurrency: widget.baseCurrency,
          maxExpense: maxExpense,
          maxDay: maxDay,
          maxDayValue: maxDayValue,
          useMyShare: _useMyShare,
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Text(
              '分类占比',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            _ScopeSwitch(
              useMyShare: _useMyShare,
              onChanged: (value) => setState(() => _useMyShare = value),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 52,
                  sections: [
                    for (final e in entries)
                      PieChartSectionData(
                        value: e.value.toDouble(),
                        color: mutedCategory(
                          colorFromHex(
                            e.key == null
                                ? '#756D64'
                                : widget.categories[e.key]?.color ?? '',
                          ),
                        ),
                        radius: 52,
                        title: e.value * 100 / total >= 6
                            ? '${(e.value * 100 / total).toStringAsFixed(0)}%'
                            : '',
                        titleStyle: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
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
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)
                          .tabular,
                    ),
                    Text(
                      _useMyShare ? '我的份额' : '账单总额',
                      style: TextStyle(fontSize: 11, color: c.ink3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // 只显示有金额的分类（¥0 隐藏）；点击展开小类别明细
        for (final e in entries)
          _CategoryBlock(
            category: e.key == null ? null : widget.categories[e.key],
            value: e.value,
            total: total,
            baseCurrency: widget.baseCurrency,
            expanded: e.key != null && _expanded.contains(e.key),
            onToggle: e.key == null
                ? () {}
                : () => setState(() {
                    if (!_expanded.remove(e.key!)) _expanded.add(e.key!);
                  }),
            children: e.key == null ? const [] : _drilldownChildren(e.key!),
          ),
        const SizedBox(height: 24),
        Text(
          '每日趋势',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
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
                          style: TextStyle(fontSize: 10, color: c.ink3).tabular,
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
                        // 金额最高的一天橙色高亮，其余中性弱化
                        color: groups[i] == maxDay
                            ? c.accent
                            : Color.lerp(c.ink3, c.paper, 0.55),
                        width: 16,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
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

    final subs =
        [
          for (final cc in widget.categories.values)
            if (cc.parentId == topId && (subTotals[cc.id] ?? 0) > 0)
              MapEntry(cc, subTotals[cc.id]!),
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

class _InsightConclusion extends StatelessWidget {
  const _InsightConclusion({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(TravelRadii.panel),
        border: Border.all(color: colors.accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_rounded, color: colors.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightMetrics extends StatelessWidget {
  const _InsightMetrics({
    required this.highestExpense,
    required this.highestDay,
    required this.dailyAverage,
    required this.baseCurrency,
  });

  final int highestExpense;
  final int highestDay;
  final int dailyAverage;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Row(
      children: [
        _MetricCell(
          label: '单笔最高',
          value: formatMoney(highestExpense, baseCurrency),
          colors: colors,
        ),
        const SizedBox(width: 8),
        _MetricCell(
          label: '最贵一天',
          value: formatMoney(highestDay, baseCurrency),
          colors: colors,
        ),
        const SizedBox(width: 8),
        _MetricCell(
          label: '日均',
          value: formatMoney(dailyAverage, baseCurrency),
          colors: colors,
        ),
      ],
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.all(TravelSpacing.sm),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TravelRadii.tile),
          border: Border.all(color: colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: colors.ink3),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: Theme.of(context).textTheme.titleSmall!
                    .copyWith(color: colors.ink, fontWeight: FontWeight.w800)
                    .tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopeSwitch extends StatelessWidget {
  const _ScopeSwitch({required this.useMyShare, required this.onChanged});

  final bool useMyShare;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Container(
      height: TravelTouch.minimum,
      padding: const EdgeInsets.all(TravelSpacing.xxs),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(TravelRadii.control),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ScopeChoice(
            label: '我的份额',
            selected: useMyShare,
            onTap: () => onChanged(true),
          ),
          _ScopeChoice(
            label: '账单总额',
            selected: !useMyShare,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _ScopeChoice extends StatelessWidget {
  const _ScopeChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? '$label，当前口径' : label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TravelRadii.control),
        child: Container(
          constraints: const BoxConstraints(minHeight: TravelTouch.minimum),
          padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.sm),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(TravelRadii.control),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: selected ? colors.accent : colors.ink3,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// 一句话总结卡：花最多 / 单笔最高 / 最贵一天（单强调色）。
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
    final c = appColors(context);
    final top = topCategory;
    final topName = top?.$1?.name ?? '未分类';
    final topValue = top?.$2 ?? 0;
    final topPct = total > 0
        ? (topValue * 100 / total).toStringAsFixed(0)
        : '0';
    final maxNote = maxExpense.note?.isNotEmpty == true ? maxExpense.note! : '';

    return Container(
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _HighlightRow(
            icon: Icons.emoji_events_outlined,
            label: '花最多',
            value:
                '「$topName」${formatMoney(topValue, baseCurrency)} · 占 $topPct%',
            valueColor: c.accent,
          ),
          Divider(height: 1, color: c.line),
          _HighlightRow(
            icon: Icons.bolt_outlined,
            label: '单笔最高',
            value: maxNote.isEmpty
                ? formatMoney(_v(maxExpense), baseCurrency)
                : '${formatMoney(_v(maxExpense), baseCurrency)}（$maxNote）',
          ),
          if (maxDay != null) ...[
            Divider(height: 1, color: c.line),
            _HighlightRow(
              icon: Icons.calendar_today_outlined,
              label: '最贵一天',
              value:
                  '${maxDay!.localDate.month}月${maxDay!.localDate.day}日 '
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
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: c.ink3),
          ),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(fontSize: 12, color: c.ink3)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: valueColor ?? c.ink,
              ).tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// 分类占比行：色点 + 名称 + 金额 + 占比条；点击展开小类别明细。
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
    final c = appColors(context);
    final raw = category == null || category!.color.isEmpty
        ? const Color(0xFF64748B)
        : colorFromHex(category!.color);
    final color = mutedCategory(raw);
    final pct = total > 0 ? (value * 100 / total).toStringAsFixed(0) : '0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
            child: Row(
              children: [
                AppIcon(emoji: category?.icon ?? '📦', size: 17),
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
                              fontWeight: FontWeight.w700,
                            ).tabular,
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 36,
                            child: Text(
                              '$pct%',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11,
                                color: c.ink3,
                              ).tabular,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // 占比条：治理色填充 + 发丝底
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          height: 4,
                          child: Stack(
                            children: [
                              Container(color: c.line),
                              FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: total > 0 ? value / total : 0,
                                child: Container(color: color),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: c.ink3,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(left: 27, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
      ],
    );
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
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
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
            style: theme.textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w700)
                .tabular,
          ),
        ],
      ),
    );
  }
}
