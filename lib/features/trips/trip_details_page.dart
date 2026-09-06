import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';
import '../../shared/currency_picker.dart';

class TripDetailsPage extends ConsumerStatefulWidget {
  const TripDetailsPage({super.key, required this.tripId});
  final int tripId;
  @override
  ConsumerState<TripDetailsPage> createState() => _TripDetailsPageState();
}

class _TripDetailsPageState extends ConsumerState<TripDetailsPage> {
  final _title = TextEditingController();
  String? _currency;
  bool _loaded = false;
  bool _busy = false;
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _update(Trip trip, {bool? ended}) async {
    if (_busy || _title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(tripRepositoryProvider)
          .update(
            trip.copyWith(
              title: _title.text.trim(),
              entryCurrency: _currency,
              isArchived: ended,
            ),
          );
      if (!mounted) return;
      if (ended == false) await rememberActiveTrip(ref, trip.id);
      if (ended == true && ref.read(activeTripIdProvider) == trip.id) {
        await rememberActiveTrip(ref, null);
      }
      if (!mounted) return;
      ref.invalidate(tripProvider(trip.id));
      ref.invalidate(tripsProvider);
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('旅行资料保存失败，请重试')));
    }
  }

  Future<void> _delete(Trip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('删除“${trip.title}”？'),
        content: const Text('这趟旅行的全部消费也会被删除，无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(tripRepositoryProvider).delete(trip.id);
      if (!mounted) return;
      if (ref.read(activeTripIdProvider) == trip.id) {
        await rememberActiveTrip(ref, null);
      }
      if (!mounted) return;
      ref.invalidate(tripsProvider);
      ref.invalidate(tripTotalsProvider);
      ref.invalidate(tripProvider(trip.id));
      ref.invalidate(expensesProvider(trip.id));
      context.go('/trips');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('删除失败，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('旅行资料')),
    body: ref
        .watch(tripProvider(widget.tripId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(tripProvider(widget.tripId)),
              child: const Text('加载失败，重试'),
            ),
          ),
          data: (trip) {
            if (trip == null) return const Center(child: Text('旅行不存在'));
            if (!_loaded) {
              _title.text = trip.title;
              _currency = trip.defaultEntryCurrency;
              _loaded = true;
            }
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextField(
                  controller: _title,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: '旅行名称'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('常用消费币种'),
                  subtitle: Text(currencyLabel(_currency!)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy
                      ? null
                      : () async {
                          final code = await showCurrencyPicker(
                            context,
                            title: '常用消费币种',
                          );
                          if (code != null && mounted) {
                            setState(() => _currency = code);
                          }
                        },
                ),
                Text(
                  '统计本币 ${trip.baseCurrency} · 常用币种只影响下一笔录入。',
                  style: TextStyle(
                    fontSize: 12,
                    color: appColors(context).ink3,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy || _title.text.trim().isEmpty
                      ? null
                      : () => _update(trip),
                  child: Text(_busy ? '正在保存…' : '保存资料'),
                ),
                const SizedBox(height: 32),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    trip.isArchived
                        ? Icons.play_arrow_outlined
                        : Icons.check_circle_outline,
                  ),
                  title: Text(trip.isArchived ? '继续这趟旅行' : '结束旅行'),
                  subtitle: Text(
                    trip.isArchived ? '设为当前旅行，继续记录' : '移到历史旅行，仍可查看和补记',
                  ),
                  onTap: _busy
                      ? null
                      : () => _update(trip, ended: !trip.isArchived),
                ),
                const SizedBox(height: 24),
                TextButton(
                  onPressed: _busy ? null : () => _delete(trip),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('删除旅行'),
                ),
              ],
            );
          },
        ),
  );
}
