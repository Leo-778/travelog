/// 创建旅行：只填名称即可，其余设置全部移除。
/// 币种默认使用「设置 → 默认币种」。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';

class TripCreatePage extends ConsumerStatefulWidget {
  const TripCreatePage({super.key});

  @override
  ConsumerState<TripCreatePage> createState() => _TripCreatePageState();
}

class _TripCreatePageState extends ConsumerState<TripCreatePage> {
  final _titleController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  bool get _canSave => _titleController.text.trim().isNotEmpty && !_saving;

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final repo = ref.read(tripRepositoryProvider);
    final baseCurrency = ref.read(defaultCurrencyProvider);
    final id = await repo.create(Trip(
      title: _titleController.text.trim(),
      baseCurrency: baseCurrency,
    ));
    // 首页列表数据已缓存，必须失效刷新，否则返回首页看不到新旅行
    ref.invalidate(tripsProvider);
    ref.invalidate(tripTotalsProvider);
    if (!mounted) return;
    // 替换当前页：返回键从账本直接回首页，不会回到空表单
    context.pushReplacement('/trip/$id');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseCurrency = ref.watch(defaultCurrencyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('新旅行')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: '旅行名称',
              hintText: '如：东京漫游',
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _canSave ? _save : null,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('创建并进入账本'),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '本币 ${currencyLabel(baseCurrency)}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.grey.shade600),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => context.push('/settings'),
                child: const Text('修改'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
