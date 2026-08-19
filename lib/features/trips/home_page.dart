/// 首页：月份主线 + 旅行行列表（活跃 + 已归档）。
/// 设计：无渐变无卡片堆叠，旅行行 + 等宽金额读数。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/month_grouping.dart';
import '../../ui/components/travel_page_header.dart';
import '../../ui/foundation/travel_tokens.dart';

/// 旅行封面底色池（低饱和中性色，按 id 稳定取色；无渐变）。
const coverTones = <Color>[
  Color(0xFF3B3F45), // 石墨
  Color(0xFF2F3B33), // 深橄榄
  Color(0xFF3A3442), // 深紫灰
  Color(0xFF3A3A52), // 深靛
  Color(0xFF4A3B35), // 深棕
  Color(0xFF2E4A4A), // 深青
];

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripsProvider);
    final totals = ref.watch(tripTotalsProvider);
    final baseCurrency = ref.watch(defaultCurrencyProvider);

    final colors = appColors(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            TravelPageHeader(
              title: '旅账',
              eyebrow: 'PERSONAL TRAVEL LEDGER',
              action: InkResponse(
                onTap: () => context.push('/settings'),
                radius: 24,
                child: SizedBox(
                  width: TravelTouch.minimum,
                  height: TravelTouch.minimum,
                  child: Icon(Icons.settings_outlined, color: colors.ink2),
                ),
              ),
              actionLabel: '设置',
            ),
            Expanded(
              child: trips.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('加载失败：$e')),
                data: (list) {
                  if (list.isEmpty) {
                    return _EmptyState(
                      onCreate: () => context.push('/trip/new'),
                    );
                  }
                  final archived = list.where((t) => t.isArchived).toList();
                  final active = list.where((t) => !t.isArchived).toList();
                  final groups = groupTripsByMonth(active);
                  final totalsMap = totals.valueOrNull ?? const <int, int>{};

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      _HomeIntro(activeCount: active.length),
                      // 月份主线：最新月份在最前
                      for (final group in groups) ...[
                        _MonthSection(
                          label: group.label,
                          count: '${group.trips.length} 次旅行',
                          children: [
                            for (final trip in group.trips)
                              _TripRow(
                                trip: trip,
                                totalMinor: totalsMap[trip.id] ?? 0,
                                baseCurrency: baseCurrency,
                                onTap: () => context.push('/trip/${trip.id}'),
                              ),
                          ],
                        ),
                      ],
                      if (archived.isNotEmpty)
                        _MonthSection(
                          label: '已归档',
                          count: '${archived.length} 次旅行',
                          children: [
                            for (final trip in archived)
                              _TripRow(
                                trip: trip,
                                totalMinor: totalsMap[trip.id] ?? 0,
                                baseCurrency: baseCurrency,
                                archived: true,
                                onTap: () => context.push('/trip/${trip.id}'),
                              ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trip/new'),
        icon: const Icon(Icons.add),
        label: const Text('新旅行'),
        backgroundColor: colors.ink,
        foregroundColor: colors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.dock),
        ),
      ),
    );
  }
}

class _HomeIntro extends StatelessWidget {
  const _HomeIntro({required this.activeCount});

  final int activeCount;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 9, 20, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              activeCount == 0 ? '把下一段路记下来' : '正在进行的旅程',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.ink2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '$activeCount 本活跃账本',
            style: TextStyle(color: colors.ink3, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '第一次旅行，\n从一张空白账本开始',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '记录出发前的机票，\n也记录路上的每一笔。',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: c.ink3,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('创建旅行'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthSection extends StatelessWidget {
  const _MonthSection({
    required this.label,
    required this.count,
    required this.children,
  });

  final String label;
  final String count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.ink2,
                ),
              ),
              const SizedBox(width: 8),
              Text(count, style: TextStyle(fontSize: 12, color: c.ink3)),
            ],
          ),
        ),
        ...children,
      ],
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.totalMinor,
    required this.baseCurrency,
    required this.onTap,
    this.archived = false,
  });

  final Trip trip;
  final int totalMinor;
  final String baseCurrency;
  final VoidCallback onTap;
  final bool archived;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final theme = Theme.of(context);
    final tone = coverTones[trip.id % coverTones.length];

    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: archived ? 0.45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              // 封面：中性底色 + 首字符（无渐变）
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tone,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: Text(
                    trip.title.characters.first,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle(),
                      style: TextStyle(fontSize: 12, color: c.ink3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatMoney(totalMinor, baseCurrency),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)
                    .tabular,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _subtitle() {
    final updated = trip.updatedAt?.toLocal();
    final when = updated == null ? '' : '${updated.month}月${updated.day}日';
    return archived
        ? (when.isEmpty ? '已归档' : '已归档 · 更新于 $when')
        : (when.isEmpty ? '更新于 —' : '更新于 $when');
  }
}
