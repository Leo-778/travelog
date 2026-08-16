/// 首页：我的旅行卡片列表（活跃 + 已归档）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../core/month_grouping.dart';

/// 旅行封面渐变色池（按 id 稳定取色）。
const coverGradients = <List<Color>>[
  [Color(0xFF00897B), Color(0xFF4DB6AC)], // teal
  [Color(0xFF5C6BC0), Color(0xFF7986CB)], // indigo
  [Color(0xFFEF6C00), Color(0xFFFFA726)], // orange
  [Color(0xFFD81B60), Color(0xFFF06292)], // pink
  [Color(0xFF7B1FA2), Color(0xFFBA68C8)], // purple
  [Color(0xFF0277BD), Color(0xFF4FC3F7)], // blue
  [Color(0xFF00695C), Color(0xFF26A69A)], // deep teal
  [Color(0xFFF9A825), Color(0xFFFDD835)], // yellow
];

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripsProvider);
    final totals = ref.watch(tripTotalsProvider);
    final baseCurrency = ref.watch(defaultCurrencyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('旅账', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: trips.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (list) {
          if (list.isEmpty) {
            return _EmptyState(onCreate: () => context.push('/trip/new'));
          }
          final archived = list.where((t) => t.isArchived).toList();
          final active = list.where((t) => !t.isArchived).toList();
          final groups = groupTripsByMonth(active);
          final totalsMap = totals.valueOrNull ?? const <int, int>{};

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  '我的旅行',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              // iOS 备忘录式：按"年月"分组（最后修改时间，最近的在前）
              for (final group in groups) ...[
                _MonthHeader(label: group.label),
                for (final trip in group.trips)
                  _TripCard(
                    trip: trip,
                    totalMinor: totalsMap[trip.id] ?? 0,
                    baseCurrency: baseCurrency,
                    onTap: () => context.push('/trip/${trip.id}'),
                  ),
              ],
              if (archived.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    '已归档',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                ),
                for (final trip in archived)
                  _TripCard(
                    trip: trip,
                    totalMinor: totalsMap[trip.id] ?? 0,
                    baseCurrency: baseCurrency,
                    onTap: () => context.push('/trip/${trip.id}'),
                  ),
              ],
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trip/new'),
        icon: const Icon(Icons.add),
        label: const Text('新旅行'),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00897B), Color(0xFF4DB6AC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Icon(Icons.luggage, size: 44, color: Colors.white),
          ),
          const SizedBox(height: 20),
          Text('开始你的旅行账本', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            '一次旅行，一本独立的账\n出发前买机票签证也能记',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: const Text('创建旅行'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.totalMinor,
    required this.baseCurrency,
    required this.onTap,
  });

  final Trip trip;
  final int totalMinor;
  final String baseCurrency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradient = coverGradients[trip.id % coverGradients.length];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // 封面：旅行名首字符 + 稳定渐变色
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    trip.title.characters.first,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  trip.title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatMoney(totalMinor, baseCurrency),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
