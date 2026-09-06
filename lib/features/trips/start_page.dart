import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';

/// 启动时恢复当前旅行；返回集合不会再次触发重定向。
class StartPage extends ConsumerWidget {
  const StartPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: ref
        .watch(tripsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(tripsProvider),
              child: const Text('加载失败，重试'),
            ),
          ),
          data: (trips) {
            final savedId = ref.read(activeTripIdProvider);
            final active = trips.where((t) => !t.isArchived);
            final current =
                active.where((t) => t.id == savedId).firstOrNull ??
                active.firstOrNull;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              if (current != null) {
                rememberActiveTrip(ref, current.id);
                context.go('/trip/${current.id}');
              } else {
                context.go('/trips');
              }
            });
            return const Center(child: CircularProgressIndicator());
          },
        ),
  );
}
