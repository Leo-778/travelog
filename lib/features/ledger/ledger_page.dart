/// 账本主页：总览卡 + 时间线/统计 Tab + 记账入口。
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
                PopupMenuButton<String>(
                  tooltip: '更多',
                  onSelected: (value) async {
                    if (value == 'rename') {
                      await _rename(context, ref, trip);
                    } else if (value == 'csv') {
                      await _exportCsv(context, ref, trip);
                    } else if (value == 'archive') {
                      await _toggleArchived(ref, trip);
                    } else if (value == 'delete') {
                      await _deleteTrip(context, ref, trip);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'rename',
                      child: Text('修改名称'),
                    ),
                    const PopupMenuItem(
                      value: 'csv',
                      child: Text('导出 CSV（Excel 可打开）'),
                    ),
                    PopupMenuItem(
                      value: 'archive',
                      child: Text(trip.isArchived ? '取消归档' : '归档（只读）'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('删除旅行'),
                    ),
                  ],
                ),
              ],
            ),
            body: Column(
              children: [
                _OverviewCard(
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
                : FloatingActionButton(
                    tooltip: '记一笔',
                    onPressed: () => showExpenseEntryPage(
                      context,
                      ref,
                      tripId: tripId,
                      baseCurrency: baseCurrency,
                    ),
                    child: const Icon(Icons.add),
                  ),
          ),
        );
      },
    );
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

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.trip,
    required this.expenses,
    required this.baseCurrency,
  });

  final Trip trip;
  final List<Expense> expenses;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = expenses.fold<int>(0, (a, e) => a + e.myShareMinor);
    final days = _tripDays(expenses);
    final dailyAvg = days <= 0 ? total : total ~/ days;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withValues(alpha: 0.75),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '总花费',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
          ),
          Text(
            formatMoney(total, baseCurrency),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _MiniStat(
                label: '日均',
                value: formatMoney(dailyAvg, baseCurrency),
              ),
              const SizedBox(width: 24),
              _MiniStat(
                label: '笔数',
                value: '${expenses.length}',
              ),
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
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
        ),
        Text(
          value,
          style: theme.textTheme.titleSmall
              ?.copyWith(color: Colors.white),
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
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = groupByDay(widget.expenses).reversed.toList();

    if (widget.expenses.isEmpty) {
      return const Center(child: Text('还没有账目，点右下角 + 记一笔'));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: groups.length,
      itemBuilder: (context, groupIndex) {
        final group = groups[groupIndex];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
              child: Row(
                children: [
                  _DayBadge(group: group),
                  const SizedBox(width: 10),
                  Text(
                    _groupDate(group),
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: Colors.grey.shade600),
                  ),
                  const Spacer(),
                  Text(
                    formatMoney(group.totalMinor, widget.baseCurrency),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            for (final expense in group.expenses)
              _ExpenseTile(
                expense: expense,
                category: widget.categories[expense.categoryId],
                baseCurrency: widget.baseCurrency,
                onTap: () => _onExpenseTap(expense),
              ),
            const SizedBox(height: 4),
          ],
        );
      },
    );
  }

  String _groupDate(DayGroup group) {
    final date = group.localDate;
    return '${date.month}月${date.day}日';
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

class _DayBadge extends StatelessWidget {
  const _DayBadge({required this.group});

  final DayGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      '${group.localDate.month}.${group.localDate.day}',
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.primary,
      ),
    );
  }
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
    final theme = Theme.of(context);
    final hasSplit = expense.myShareMinor != expense.totalBaseMinor;
    final foreign = expense.currency != baseCurrency;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: _categoryColor(category).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Center(
          child: AppIcon(emoji: category?.icon ?? '📦', size: 21),
        ),
      ),
      title: Text(
        category?.name ?? '未分类',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        [
          if (expense.note != null) expense.note!,
          _timeOf(expense),
          if (hasSplit) _splitTag(expense),
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            foreign
                ? '${formatMoney(expense.amountMinor, expense.currency)} ≈ '
                    '${formatMoney(expense.totalBaseMinor, baseCurrency)}'
                : formatMoney(expense.totalBaseMinor, baseCurrency),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hasSplit)
            Text(
              '我 ${formatMoney(expense.myShareMinor, baseCurrency)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Color _categoryColor(Category? c) {
    if (c == null || c.color.isEmpty) return Colors.blueGrey;
    var s = c.color.replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF607D8B);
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
