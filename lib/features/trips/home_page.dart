import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models.dart';
import '../../core/money_format.dart';
import '../../ui/components/trip_cover.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = appColors(context);
    final totals = ref.watch(tripTotalsProvider);
    final activeId = ref.watch(activeTripIdProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('旅账'),
        actions: [
          IconButton(
            tooltip: '应用设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ref
          .watch(tripsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(tripsProvider),
                child: const Text('旅行加载失败，重试'),
              ),
            ),
            data: (list) => ListView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
              children: [
                Text('我的旅行', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text('一次旅行，一本独立的账。', style: TextStyle(color: c.ink3)),
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  onPressed: () => context.push('/trip/new'),
                  icon: const Icon(Icons.add),
                  label: Text(list.isEmpty ? '创建旅行' : '新建旅行'),
                ),
                const SizedBox(height: 24),
                if (list.isEmpty) ...[
                  const SizedBox(height: 60),
                  Icon(Icons.luggage_outlined, size: 42, color: c.ink3),
                  const SizedBox(height: 16),
                  const Text('还没有旅行', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(
                    '给下一段旅程留个位置。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.ink3),
                  ),
                ],
                for (final trip in list.where((t) => !t.isArchived)) ...[
                  _TripCard(
                    trip: trip,
                    total: totals.valueOrNull?[trip.id],
                    current: trip.id == activeId,
                    onTap: () async {
                      await rememberActiveTrip(ref, trip.id);
                      if (context.mounted) context.push('/trip/${trip.id}');
                    },
                  ),
                  const SizedBox(height: 22),
                ],
                if (list.any((t) => t.isArchived)) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '走过的旅行',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  for (final trip in list.where((t) => t.isArchived)) ...[
                    _TripCard(
                      trip: trip,
                      total: totals.valueOrNull?[trip.id],
                      current: false,
                      onTap: () => context.push('/trip/${trip.id}'),
                    ),
                    const SizedBox(height: 20),
                  ],
                ],
              ],
            ),
          ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.total,
    required this.current,
    required this.onTap,
  });
  final Trip trip;
  final int? total;
  final bool current;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Semantics(
      button: true,
      label: '打开${trip.title}',
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TripCover(tripId: trip.id, height: trip.isArchived ? 110 : 170),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      trip.isArchived
                          ? '已结束'
                          : current
                          ? '正在旅行'
                          : '进行中',
                      style: TextStyle(
                        color: trip.isArchived ? c.ink3 : c.accent,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '我的花费 · ${trip.baseCurrency}',
                                style: TextStyle(color: c.ink3, fontSize: 12),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                total == null
                                    ? '—'
                                    : formatMoney(total!, trip.baseCurrency),
                                style: Theme.of(
                                  context,
                                ).textTheme.titleLarge?.tabular,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_rounded, color: c.ink3),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
