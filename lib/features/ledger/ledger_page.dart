/// 旅行详情：统一总览 + 账目 / 洞察 / 报告三章 + 记账入口。
/// 右上角菜单：修改名称 / 导出 CSV / 归档 / 删除。
/// 币种一律使用「设置 → 默认币种」。
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' as cupertino;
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
import '../../core/report_document.dart';
import '../../core/report_template.dart';
import '../../shared/app_icon.dart';
import '../../ui/components/chapter_switcher.dart';
import '../../ui/foundation/travel_tokens.dart';
import 'expense_entry_page.dart';
import 'report_page.dart';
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
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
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
          length: 3,
          child: Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  _TripTopBar(
                    title: trip.title,
                    archived: trip.isArchived,
                    onBack: () => Navigator.of(context).maybePop(),
                    onMore: () => _showActions(context, ref, trip),
                  ),
                  _OverviewPanel(
                    trip: trip,
                    expenses: expenses,
                    baseCurrency: baseCurrency,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      TravelSpacing.md,
                      TravelSpacing.xs,
                      TravelSpacing.md,
                      TravelSpacing.sm,
                    ),
                    child: Builder(
                      builder: (context) => ChapterSwitcher(
                        controller: DefaultTabController.of(context),
                        labels: const ['账目', '洞察', '报告'],
                      ),
                    ),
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
                        _ReportChapter(
                          trip: trip,
                          expenses: expenses,
                          categories: categories,
                          baseCurrency: baseCurrency,
                          onOpenExport: () =>
                              context.push('/trip/$tripId/report'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
  Future<void> _showActions(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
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
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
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

  Future<void> _exportCsv(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final expenses = await ref
        .read(expenseRepositoryProvider)
        .getByTrip(trip.id);
    if (!context.mounted) return;
    if (expenses.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('还没有账目可导出')));
      return;
    }
    final categories = await ref.read(categoryRepositoryProvider).getAllAsMap();
    final csv = buildExpensesCsv(expenses: expenses, categories: categories);
    final bytes = utf8.encode(csv);
    await Share.shareXFiles([
      XFile.fromData(bytes, mimeType: 'text/csv', name: '${trip.title}-账目.csv'),
    ], text: '${trip.title} 账目导出');
  }

  Future<void> _toggleArchived(WidgetRef ref, Trip trip) async {
    await ref
        .read(tripRepositoryProvider)
        .setArchived(trip.id, !trip.isArchived);
    ref.invalidate(tripProvider(trip.id));
    ref.invalidate(tripsProvider);
  }

  Future<void> _deleteTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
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

class _TripTopBar extends StatelessWidget {
  const _TripTopBar({
    required this.title,
    required this.archived,
    required this.onBack,
    required this.onMore,
  });

  final String title;
  final bool archived;
  final VoidCallback onBack;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TravelSpacing.sm,
            TravelSpacing.xs,
            TravelSpacing.sm,
            TravelSpacing.xxs,
          ),
          child: Row(
            children: [
              _TopBarAction(
                tooltip: '返回',
                icon: Icons.arrow_back_rounded,
                onPressed: onBack,
              ),
              const SizedBox(width: TravelSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      archived ? '已归档旅行' : '旅行账本',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: archived ? colors.ink3 : colors.accent,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TravelSpacing.sm),
              _TopBarAction(
                tooltip: '更多',
                icon: Icons.more_horiz_rounded,
                onPressed: onMore,
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          top: TravelSpacing.xs,
          child: Opacity(
            opacity: 0,
            child: cupertino.CupertinoNavigationBarBackButton(
              onPressed: onBack,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopBarAction extends StatelessWidget {
  const _TopBarAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.control),
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: TravelTouch.minimum,
            child: Icon(icon, size: 21, color: colors.ink2),
          ),
        ),
      ),
    );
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
    final days = groupByDay(expenses).length;
    final dailyAvg = days <= 0 ? total : total ~/ days;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        TravelSpacing.md,
        TravelSpacing.xs,
        TravelSpacing.md,
        TravelSpacing.xxs,
      ),
      padding: const EdgeInsets.all(TravelSpacing.md),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(TravelRadii.panel),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('总花费 · 我的份额', style: TextStyle(fontSize: 12, color: c.ink3)),
          const SizedBox(height: TravelSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(total, baseCurrency),
              style: theme.textTheme.headlineLarge!
                  .copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)
                  .tabular,
            ),
          ),
          const SizedBox(height: TravelSpacing.sm),
          Row(
            children: [
              _MiniStat(
                label: '日均',
                value: formatMoney(dailyAvg, baseCurrency),
              ),
              const SizedBox(width: TravelSpacing.xl),
              _MiniStat(label: '笔数', value: '${expenses.length}'),
              const SizedBox(width: TravelSpacing.xl),
              _MiniStat(label: '记账日', value: '$days'),
            ],
          ),
        ],
      ),
    );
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
        Text(label, style: TextStyle(fontSize: 11, color: c.ink3)),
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

class _ReportChapter extends StatelessWidget {
  const _ReportChapter({
    required this.trip,
    required this.expenses,
    required this.categories,
    required this.baseCurrency,
    required this.onOpenExport,
  });

  final Trip trip;
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final String baseCurrency;
  final VoidCallback onOpenExport;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    if (expenses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TravelSpacing.xl),
          child: Text(
            '记下第一笔开销后，这里会生成可分享的旅行报告',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.ink3),
          ),
        ),
      );
    }

    final document = buildReportDocument(
      trip: trip,
      expenses: expenses,
      categories: categories,
      baseCurrency: baseCurrency,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TravelSpacing.md,
        TravelSpacing.sm,
        TravelSpacing.md,
        TravelSpacing.xxl,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('报告预览', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: TravelSpacing.xxs),
                  Text(
                    '三种版面可选；图片展示全部分类，PDF 收录完整明细',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: TravelSpacing.sm),
            FilledButton(onPressed: onOpenExport, child: const Text('导出')),
          ],
        ),
        const SizedBox(height: TravelSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(TravelRadii.panel),
          child: ReportContent(
            summary: document.imageSummary,
            template: ReportTemplate.journeyPoster,
            width: double.infinity,
          ),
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
        child: Text('还没有账目，点右下角 + 记一笔', style: TextStyle(color: c.ink3)),
      );
    }

    return CustomScrollView(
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
            delegate: SliverChildBuilderDelegate((context, j) {
              final expense = groups[i].expenses[j];
              return _ExpenseTile(
                expense: expense,
                category: widget.categories[expense.categoryId],
                baseCurrency: widget.baseCurrency,
                onTap: () => _onExpenseTap(expense),
              );
            }, childCount: groups[i].expenses.length),
          ),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 120)),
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
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已归档的账本为只读')));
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

  static const _height = TravelTouch.minimum;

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
      color: c.paper,
      padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    '${group.localDate.month}月${group.localDate.day}日 '
                    '${const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][group.localDate.weekday - 1]}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: c.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isToday) ...[
                  const SizedBox(width: TravelSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: TravelSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '今天',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: TravelSpacing.xs),
          Text(
            formatMoney(group.totalMinor, baseCurrency),
            style: theme.textTheme.titleSmall!
                .copyWith(fontWeight: FontWeight.w800)
                .tabular,
          ),
          const SizedBox(width: TravelSpacing.xxs),
          Semantics(
            button: true,
            label: '跳转日期',
            child: InkWell(
              onTap: onJump,
              borderRadius: BorderRadius.circular(TravelRadii.control),
              child: SizedBox.square(
                dimension: TravelTouch.minimum,
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 18,
                  color: c.ink3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
    final hasNote = expense.note?.trim().isNotEmpty == true;
    final primaryLabel = hasNote
        ? expense.note!.trim()
        : category?.name ?? '未分类';

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(
          horizontal: TravelSpacing.md,
          vertical: TravelSpacing.xs,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            // 分类：圆形底 + 小图标
            Container(
              width: TravelTouch.minimum,
              height: TravelTouch.minimum,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(TravelRadii.tile),
                border: Border.all(color: c.line),
              ),
              child: Center(
                child: AppIcon(emoji: category?.icon ?? '📦', size: 17),
              ),
            ),
            const SizedBox(width: TravelSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primaryLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (hasNote) category?.name ?? '未分类',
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
