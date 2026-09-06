import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/csv_export.dart';
import '../../core/grouping.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../shared/category_icon.dart';
import '../../shared/share_origin.dart';
import '../../ui/components/chapter_switcher.dart';
import '../../ui/components/trip_cover.dart';
import 'expense_entry_page.dart';
import 'stats_view.dart';

class LedgerPage extends ConsumerStatefulWidget {
  const LedgerPage({super.key, required this.tripId});
  final int tripId;
  @override
  ConsumerState<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends ConsumerState<LedgerPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  bool _myShare = true;
  int? _categoryId;
  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _back() {
    if (_categoryId != null) {
      setState(() => _categoryId = null);
      _tabs.animateTo(1);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/trips');
    }
  }

  Future<void> _exportCsv(Trip trip) async {
    try {
      final expenses = await ref
          .read(expenseRepositoryProvider)
          .getByTrip(trip.id);
      final categories = await ref
          .read(categoryRepositoryProvider)
          .getAllAsMap(includeHidden: true);
      if (!mounted) return;
      await Share.shareXFiles([
        XFile.fromData(
          utf8.encode(
            buildExpensesCsv(expenses: expenses, categories: categories),
          ),
          mimeType: 'text/csv',
          name: '${trip.title}-消费.csv',
        ),
      ], sharePositionOrigin: sharePositionOriginFor(context));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('导出失败，请重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final expensesAsync = ref.watch(expensesProvider(widget.tripId));
    final categoriesAsync = ref.watch(categoriesProvider);
    final c = appColors(context);
    return tripAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(tripProvider(widget.tripId)),
            child: const Text('旅行加载失败，重试'),
          ),
        ),
      ),
      data: (trip) {
        if (trip == null) {
          return Scaffold(
            appBar: AppBar(
              leading: BackButton(onPressed: () => context.go('/trips')),
            ),
            body: const Center(child: Text('旅行不存在')),
          );
        }
        final expenses = expensesAsync.valueOrNull ?? <Expense>[];
        final categories = {
          for (final cat in categoriesAsync.valueOrNull ?? <Category>[])
            cat.id: cat,
        };
        final filtered = _categoryId == null
            ? expenses
            : expenses
                  .where(
                    (e) =>
                        e.categoryId == _categoryId ||
                        categories[e.categoryId]?.parentId == _categoryId,
                  )
                  .toList();
        final total = expenses.fold<int>(
          0,
          (a, e) => a + (_myShare ? e.myShareMinor : e.totalBaseMinor),
        );
        return PopScope(
          canPop: context.canPop() && _categoryId == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _back();
          },
          child: Scaffold(
            appBar: AppBar(
              leading: BackButton(onPressed: _back),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    trip.isArchived ? '已结束' : '正在旅行',
                    style: TextStyle(fontSize: 12, color: c.ink3),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: '旅行资料',
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () => context.push('/trip/${trip.id}/details'),
                ),
              ],
            ),
            body: expensesAsync.isLoading && !expensesAsync.hasValue
                ? const Center(child: CircularProgressIndicator())
                : expensesAsync.hasError || categoriesAsync.hasError
                ? Center(
                    child: TextButton(
                      onPressed: () {
                        ref.invalidate(expensesProvider(trip.id));
                        ref.invalidate(categoriesProvider);
                      },
                      child: const Text('消费加载失败，重试'),
                    ),
                  )
                : NestedScrollView(
                    headerSliverBuilder: (context, innerScrolled) => [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 12, 22, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TripCover(tripId: trip.id),
                              const SizedBox(height: 12),
                              Semantics(
                                label: _myShare ? '我的花费，当前口径' : '账单总额，当前口径',
                                button: true,
                                child: TextButton(
                                  key: const ValueKey('scope-toggle'),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    alignment: Alignment.centerLeft,
                                  ),
                                  onPressed: () =>
                                      setState(() => _myShare = !_myShare),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${_myShare ? '我的花费' : '账单总额'} · ${trip.baseCurrency}',
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.unfold_more, size: 16),
                                    ],
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  formatMoney(total, trip.baseCurrency),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineLarge?.tabular,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${expenses.length} 笔记录',
                                style: TextStyle(color: c.ink3, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _TabsHeader(
                          child: ChapterSwitcher(
                            controller: _tabs,
                            labels: const ['消费记录', '花费分析'],
                          ),
                          color: c.paper,
                        ),
                      ),
                    ],
                    body: TabBarView(
                      controller: _tabs,
                      children: [
                        _Records(
                          trip: trip,
                          expenses: filtered,
                          categories: categories,
                          myShare: _myShare,
                          filter: _categoryId == null
                              ? null
                              : categories[_categoryId]?.name ?? '未分类',
                          clearFilter: () => setState(() => _categoryId = null),
                        ),
                        StatsView(
                          expenses: expenses,
                          categories: categories,
                          baseCurrency: trip.baseCurrency,
                          useMyShare: _myShare,
                          onCategory: (id) {
                            setState(() => _categoryId = id);
                            _tabs.animateTo(0);
                          },
                          onReport: () =>
                              context.push('/trip/${trip.id}/report'),
                          onCsv: () => _exportCsv(trip),
                        ),
                      ],
                    ),
                  ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
                child: FilledButton.icon(
                  key: const ValueKey('add-expense'),
                  onPressed: () => showExpenseEntryPage(
                    context,
                    ref,
                    tripId: trip.id,
                    baseCurrency: trip.baseCurrency,
                    tripTitle: trip.title,
                    entryCurrency: trip.defaultEntryCurrency,
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(trip.isArchived ? '补记一笔' : '记一笔'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.child, required this.color});
  final Widget child;
  final Color color;
  @override
  double get minExtent => 64;
  @override
  double get maxExtent => 64;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(
    color: color,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
      child: child,
    ),
  );
  @override
  bool shouldRebuild(_TabsHeader old) => true;
}

class _Records extends ConsumerStatefulWidget {
  const _Records({
    required this.trip,
    required this.expenses,
    required this.categories,
    required this.myShare,
    required this.filter,
    required this.clearFilter,
  });
  final Trip trip;
  final List<Expense> expenses;
  final Map<int, Category> categories;
  final bool myShare;
  final String? filter;
  final VoidCallback clearFilter;
  @override
  ConsumerState<_Records> createState() => _RecordsState();
}

class _RecordsState extends ConsumerState<_Records>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = appColors(context);
    final groups = groupByDay(widget.expenses).reversed;
    return ListView(
      key: PageStorageKey('records-${widget.trip.id}'),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
      children: [
        if (widget.filter != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.filter} · ${widget.expenses.length} 笔',
                  style: TextStyle(color: c.accent),
                ),
              ),
              TextButton(
                onPressed: widget.clearFilter,
                child: const Text('全部记录'),
              ),
            ],
          ),
        if (widget.expenses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 36, color: c.ink3),
                const SizedBox(height: 16),
                Text(widget.filter == null ? '还没有消费记录' : '这个分类还没有消费'),
                const SizedBox(height: 8),
                Text(
                  '记下第一笔，让旅程有迹可循。',
                  style: TextStyle(color: c.ink3, fontSize: 12),
                ),
              ],
            ),
          ),
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${group.localDate.month}月${group.localDate.day}日',
                    style: TextStyle(color: c.ink3, fontSize: 12),
                  ),
                ),
                Text(
                  formatMoney(
                    group.expenses.fold<int>(
                      0,
                      (a, e) =>
                          a +
                          (widget.myShare ? e.myShareMinor : e.totalBaseMinor),
                    ),
                    widget.trip.baseCurrency,
                  ),
                  style: TextStyle(color: c.ink3, fontSize: 12).tabular,
                ),
              ],
            ),
          ),
          for (final expense in group.expenses.reversed) _expense(expense, c),
        ],
      ],
    );
  }

  Widget _expense(Expense e, AppColors c) {
    final cat = widget.categories[e.categoryId];
    final local = e.occurredAtUtc.add(Duration(minutes: e.tzOffsetMinutes));
    return InkWell(
      key: ValueKey('expense-${e.id}'),
      onTap: () => showExpenseEntryPage(
        context,
        ref,
        tripId: widget.trip.id,
        baseCurrency: widget.trip.baseCurrency,
        tripTitle: widget.trip.title,
        initial: e,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: CategoryIcon(category: cat, size: 23),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.note?.isNotEmpty == true ? e.note! : cat?.name ?? '未分类',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} · ${cat?.name ?? '未分类'}${e.splitMode == SplitMode.solo ? '' : ' · 已分摊'}',
                    style: TextStyle(fontSize: 12, color: c.ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(
                      widget.myShare ? e.myShareMinor : e.totalBaseMinor,
                      widget.trip.baseCurrency,
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600).tabular,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatMinor(e.amountMinor)} ${e.currency}',
                    style: TextStyle(fontSize: 12, color: c.ink3).tabular,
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
