/// 账本主页：总览读数块 + 时间线/统计 Tab + 记账入口。
/// 设计：读数块（小标签 + 大等宽数字）+ 时间主线（今天橙点）。
/// 右上角菜单：修改名称 / 导出 CSV / 归档 / 删除。
/// 币种一律使用「设置 → 默认币种」。
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/csv_export.dart';
import '../../core/grouping.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../shared/app_icon.dart';
import 'expense_entry_page.dart';
import 'stats_view.dart';

class LedgerPage extends ConsumerWidget {
  const LedgerPage({super.key, required this.tripId});

  final int tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripAsync = ref.watch(tripProvider(tripId));
    final expensesAsync = ref.watch(expensesProvider(tripId));
    final categoriesAsync = ref.watch(categoriesProvider);
    final baseCurrency = ref.watch(defaultCurrencyProvider);

    return tripAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(body: Center(child: Text('加载失败：$e'))),
      data: (trip) {
        if (trip == null) {
          return const Scaffold(body: Center(child: Text('旅行不存在')));
        }
        final expenses = expensesAsync.valueOrNull ?? const <Expense>[];
        final categories = {
          for (final c in categoriesAsync.valueOrNull ?? const <Category>[])
            c.id: c,
        };

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(trip.title),
              actions: [
                IconButton(
                  tooltip: '旅行报告',
                  icon: const Icon(Icons.image_outlined),
                  onPressed: () => context.push('/trip/$tripId/report'),
                ),
                IconButton(
                  tooltip: '更多',
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showActions(context, ref, trip),
                ),
              ],
            ),
            body: Column(
              children: [
                _OverviewPanel(
                  trip: trip,
                  expenses: expenses,
                  baseCurrency: baseCurrency,
                ),
                const TabBar(
                  tabs: [Tab(text: '时间线'), Tab(text: '统计')],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _TimelineView(
                        trip: trip,
                        expenses: expenses,
                        categories: categories,
                        baseCurrency: baseCurrency,
                      ),
                      StatsView(
                        expenses: expenses,
                        categories: categories,
                        baseCurrency: baseCurrency,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            floatingActionButton: trip.isArchived
                ? null
                : _EntryFab(tripId: tripId, baseCurrency: baseCurrency),
          ),
        );
      },
    );
  }

  /// 自定义底部操作面板（替代原生 PopupMenuButton 下拉）。
  Future<void> _showActions(BuildContext context, WidgetRef ref, Trip trip) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                '账本操作',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            _SheetActionRow(
              icon: Icons.edit_outlined,
              label: '修改名称',
              onTap: () => Navigator.of(context).pop('rename'),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _SheetActionRow(
              icon: Icons.table_view_outlined,
              label: '导出 CSV（Excel 可打开）',
              onTap: () => Navigator.of(context).pop('csv'),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _SheetActionRow(
              icon: Icons.archive_outlined,
              label: trip.isArchived ? '取消归档' : '归档（只读）',
              onTap: () => Navigator.of(context).pop('archive'),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _SheetActionRow(
              icon: Icons.delete_outline,
              label: '删除旅行',
              color: Theme.of(context).colorScheme.error,
              onTap: () => Navigator.of(context).pop('delete'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'rename':
        await _rename(context, ref, trip);
      case 'csv':
        await _exportCsv(context, ref, trip);
      case 'archive':
        await _toggleArchived(ref, trip);
      case 'delete':
        await _deleteTrip(context, ref, trip);
    }
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, Trip trip) async {
    final controller = TextEditingController(text: trip.title);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('修改名称'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '旅行名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = controller.text.trim();
    if (name.isEmpty || name == trip.title) return;
    await ref.read(tripRepositoryProvider).update(trip.copyWith(title: name));
    ref.invalidate(tripProvider(trip.id));
    ref.invalidate(tripsProvider);
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref, Trip trip) async {
    final expenses =
        await ref.read(expenseRepositoryProvider).getByTrip(trip.id);
    if (!context.mounted) return;
    if (expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('还没有账目可导出')),
      );
      return;
    }
    final categories =
        await ref.read(categoryRepositoryProvider).getAllAsMap();
    final csv = buildExpensesCsv(expenses: expenses, categories: categories);
    final bytes = utf8.encode(csv);
    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'text/csv', name: '${trip.title}-账目.csv')],
      text: '${trip.title} 账目导出',
    );
  }

  Future<void> _toggleArchived(WidgetRef ref, Trip trip) async {
    await ref.read(tripRepositoryProvider).setArchived(trip.id, !trip.isArchived);
    ref.invalidate(tripProvider(trip.id));
    ref.invalidate(tripsProvider);
  }

  Future<void> _deleteTrip(BuildContext context, WidgetRef ref, Trip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除旅行？'),
        content: Text('「${trip.title}」及其全部账目将被永久删除，无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(tripRepositoryProvider).delete(trip.id);
    ref.invalidate(tripsProvider);
    ref.invalidate(tripTotalsProvider);
    if (!context.mounted) return;
    context.go('/');
  }
}

/// 总览读数块：小标签 + 大等宽数字 + 元信息行（无渐变）。
class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({
    required this.trip,
    required this.expenses,
    required this.baseCurrency,
  });

  final Trip trip;
  final List<Expense> expenses;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final theme = Theme.of(context);
    final total = expenses.fold<int>(0, (a, e) => a + e.myShareMinor);
    final days = _tripDays(expenses);
    final dailyAvg = days <= 0 ? total : total ~/ days;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '总花费 · 我的份额',
            style: TextStyle(fontSize: 12, color: c.ink3),
          ),
          const SizedBox(height: 4),
          Text(
            formatMoney(total, baseCurrency),
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ).tabular,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _MiniStat(
                label: '日均',
                value: formatMoney(dailyAvg, baseCurrency),
              ),
              const SizedBox(width: 22),
              _MiniStat(label: '笔数', value: '${expenses.length}'),
              const SizedBox(width: 22),
              _MiniStat(label: '天数', value: '$days'),
            ],
          ),
        ],
      ),
    );
  }

  /// 实际记账天数（首笔到最后笔）；无账目为 0。
  int _tripDays(List<Expense> expenses) {
    if (expenses.isEmpty) return 0;
    final first = expenses.first.occurredAtUtc;
    final last = expenses.last.occurredAtUtc;
    return last.difference(first).inDays + 1;
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: c.ink3),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: theme.textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700)
              .tabular,
        ),
      ],
    );
  }
}

class _TimelineView extends ConsumerStatefulWidget {
  const _TimelineView({
    required this.trip,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
  });

  final Trip trip;
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;

  @override
  ConsumerState<_TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends ConsumerState<_TimelineView> {
  /// 每个日组的 GlobalKey，用于月份/日期跳转（ensureVisible）。
  final Map<int, GlobalKey> _dayKeys = {};

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final groups = groupByDay(widget.expenses).reversed.toList();

    if (widget.expenses.isEmpty) {
      return Center(
        child: Text(
          '还没有账目，点右下角 + 记一笔',
          style: TextStyle(color: c.ink3),
        ),
      );
    }

    return Stack(
      children: [
        // 时间主线：贯穿全屏的竖线（今天节点压在其上）
        Positioned(
          left: 37,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Container(width: 1, color: c.line),
          ),
        ),
        CustomScrollView(
          slivers: [
            for (var i = 0; i < groups.length; i++) ...[
              SliverPersistentHeader(
                key: _dayKeys.putIfAbsent(i, () => GlobalKey()),
                pinned: true,
                delegate: _DayHeaderDelegate(
                  group: groups[i],
                  isToday: _isToday(groups[i]),
                  baseCurrency: widget.baseCurrency,
                  onJump: () => _openJump(groups),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, j) {
                    final expense = groups[i].expenses[j];
                    return _ExpenseTile(
                      expense: expense,
                      category: widget.categories[expense.categoryId],
                      baseCurrency: widget.baseCurrency,
                      onTap: () => _onExpenseTap(expense),
                    );
                  },
                  childCount: groups[i].expenses.length,
                ),
              ),
            ],
            const SliverPadding(padding: EdgeInsets.only(bottom: 120)),
          ],
        ),
      ],
    );
  }

  bool _isToday(DayGroup group) {
    final now = DateTime.now();
    return group.localDate.year == now.year &&
        group.localDate.month == now.month &&
        group.localDate.day == now.day;
  }

  String _weekday(DateTime d) =>
      const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][d.weekday - 1];

  /// 月份/日期跳转：底部面板列出全部日组，点选后滚动到该日。
  Future<void> _openJump(List<DayGroup> groups) async {
    final c = appColors(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Text(
                  '跳到哪一天',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              // 按月份分组的日列表
              for (final section in _monthSections(groups)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Text(
                    section.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.ink3,
                    ),
                  ),
                ),
                for (final item in section.items)
                  InkWell(
                    onTap: () => Navigator.of(context).pop(item.index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${item.group.localDate.month}月'
                            '${item.group.localDate.day}日 '
                            '${_weekday(item.group.localDate)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_isToday(item.group)) ...[
                            const SizedBox(width: 8),
                            Text(
                              '今天',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.accent,
                              ),
                            ),
                          ],
                          const SizedBox(width: 10),
                          Text(
                            _dayLabel(item.group),
                            style: TextStyle(fontSize: 12, color: c.ink3),
                          ),
                          const Spacer(),
                          Text(
                            formatMoney(
                              item.group.totalMinor,
                              widget.baseCurrency,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ).tabular,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final key = _dayKeys[picked];
    if (key?.currentContext == null) return;
    await Scrollable.ensureVisible(
      key!.currentContext!,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.0,
    );
  }

  List<_JumpSection> _monthSections(List<DayGroup> groups) {
    final sections = <_JumpSection>[];
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      final label = '${g.localDate.year}年${g.localDate.month}月';
      if (sections.isEmpty || sections.last.label != label) {
        sections.add(_JumpSection(label: label, items: []));
      }
      sections.last.items.add(_JumpItem(index: i, group: g));
    }
    return sections;
  }

  String _dayLabel(DayGroup group) {
    final label = group.label;
    if (label == null) return '';
    if (label == '出发前') return '出发前';
    if (label == '返程后') return '返程后';
    return label.replaceFirst('Day ', 'Day ');
  }

  Future<void> _onExpenseTap(Expense expense) async {
    if (widget.trip.isArchived) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已归档的账本为只读')),
      );
      return;
    }
    await showExpenseEntryPage(
      context,
      ref,
      tripId: widget.trip.id,
      baseCurrency: widget.baseCurrency,
      initial: expense,
    );
  }
}

class _JumpSection {
  _JumpSection({required this.label, required this.items});

  final String label;
  final List<_JumpItem> items;
}

class _JumpItem {
  _JumpItem({required this.index, required this.group});

  final int index;
  final DayGroup group;
}

/// 吸顶日期头：节点（今天橙点+光晕）+ 日期 + Day N + 当日小计 + 跳转入口。
class _DayHeaderDelegate extends SliverPersistentHeaderDelegate {
  _DayHeaderDelegate({
    required this.group,
    required this.isToday,
    required this.baseCurrency,
    required this.onJump,
  });

  final DayGroup group;
  final bool isToday;
  final String baseCurrency;
  final VoidCallback onJump;

  static const _height = 46.0;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final c = appColors(context);
    final theme = Theme.of(context);
    return Container(
      color: c.paper, // 吸顶时盖住滚过的行
      padding: const EdgeInsets.only(left: 20, right: 12),
      child: Row(
        children: [
          // 节点（中心对齐时间主线 x=38）
          SizedBox(
            width: 12,
            child: Center(
              child: Container(
                width: isToday ? 12 : 7,
                height: isToday ? 12 : 7,
                decoration: BoxDecoration(
                  color: isToday ? c.accent : c.ink3.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  boxShadow: isToday
                      ? [
                          BoxShadow(
                            color: c.accent.withValues(alpha: 0.45),
                            blurRadius: 7,
                            spreadRadius: 2,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${group.localDate.month}月${group.localDate.day}日 '
            '${const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][group.localDate.weekday - 1]}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isToday ? c.ink : c.ink2,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _dayLabel(group),
            style: TextStyle(fontSize: 11, color: c.ink3),
          ),
          if (isToday) ...[
            const SizedBox(width: 8),
            Text(
              '今天',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: c.accent,
              ),
            ),
          ],
          const Spacer(),
          Text(
            formatMoney(group.totalMinor, baseCurrency),
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)
                .tabular,
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onJump,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: c.ink3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _dayLabel(DayGroup group) {
    final label = group.label;
    if (label == null) return '';
    if (label == '出发前') return '· 出发前';
    if (label == '返程后') return '· 返程后';
    return '· $label';
  }

  @override
  bool shouldRebuild(_DayHeaderDelegate oldDelegate) =>
      oldDelegate.group != group ||
      oldDelegate.isToday != isToday ||
      oldDelegate.baseCurrency != baseCurrency;
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.expense,
    required this.category,
    required this.baseCurrency,
    required this.onTap,
  });

  final Expense expense;
  final Category? category;
  final String baseCurrency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final hasSplit = expense.myShareMinor != expense.totalBaseMinor;
    final foreign = expense.currency != baseCurrency;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(36, 12, 20, 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            // 分类：圆形底 + 小图标
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.surface2,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: AppIcon(emoji: category?.icon ?? '📦', size: 17),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category?.name ?? '未分类',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (expense.note != null) expense.note!,
                      _timeOf(expense),
                      if (hasSplit) _splitTag(expense),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.ink3, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  foreign
                      ? '${formatMoney(expense.amountMinor, expense.currency)} ≈ '
                          '${formatMoney(expense.totalBaseMinor, baseCurrency)}'
                      : formatMoney(expense.totalBaseMinor, baseCurrency),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ).tabular,
                ),
                if (hasSplit)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '我 ${formatMoney(expense.myShareMinor, baseCurrency)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.accent,
                        fontWeight: FontWeight.w700,
                      ).tabular,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _timeOf(Expense e) {
    final local = e.occurredAtUtc.add(Duration(minutes: e.tzOffsetMinutes));
    return DateFormat.Hm().format(local);
  }

  String _splitTag(Expense e) => switch (e.splitMode) {
        SplitMode.equal => 'AA',
        SplitMode.custom => '自定义分摊',
        SplitMode.solo => '',
      };
}

/// 记一笔 FAB：只属于时间线 Tab（统计页不显示）。
class _EntryFab extends ConsumerWidget {
  const _EntryFab({required this.tripId, required this.baseCurrency});

  final int tripId;
  final String baseCurrency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.index != 0) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          tooltip: '记一笔',
          onPressed: () => showExpenseEntryPage(
            context,
            ref,
            tripId: tripId,
            baseCurrency: baseCurrency,
          ),
          icon: const Icon(Icons.add),
          label: const Text('记一笔'),
        );
      },
    );
  }
}

/// 底部操作面板行：图标 + 文字（自定义，无 ListTile 原生外观）。
class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final col = color ?? appColors(context).ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 20, color: col),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: col,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
