/// 创建旅行：只填名称即可，其余设置全部移除。
/// 币种默认使用「设置 → 默认币种」。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';
import '../../ui/components/travel_page_header.dart';
import '../../ui/foundation/travel_tokens.dart';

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
    final id = await repo.create(
      Trip(title: _titleController.text.trim(), baseCurrency: baseCurrency),
    );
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
    final colors = appColors(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            TravelPageHeader(
              title: '新旅行',
              eyebrow: 'A NEW CHAPTER',
              onBack: () => Navigator.of(context).maybePop(),
              showBackButton: false,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  TravelSpacing.lg,
                  TravelSpacing.sm,
                  TravelSpacing.lg,
                  TravelSpacing.xxl,
                ),
                children: [
                  Text(
                    '先给这段路一个名字',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: TravelSpacing.xs),
                  Text(
                    '之后的花费、日期和回忆，都会收在这一本账里。',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.ink3,
                    ),
                  ),
                  const SizedBox(height: TravelSpacing.xl),
                  TextField(
                    controller: _titleController,
                    autofocus: true,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      labelText: '旅行名称',
                      hintText: '如：东京漫游',
                      filled: true,
                      fillColor: colors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TravelRadii.tile),
                        borderSide: BorderSide(color: colors.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TravelRadii.tile),
                        borderSide: BorderSide(color: colors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TravelRadii.tile),
                        borderSide: BorderSide(color: colors.accent, width: 2),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: TravelSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(TravelSpacing.sm),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(TravelRadii.tile),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.currency_exchange_rounded,
                          size: 19,
                          color: colors.accent,
                        ),
                        const SizedBox(width: TravelSpacing.xs),
                        Expanded(
                          child: Text(
                            '本币 ${currencyLabel(baseCurrency)}',
                            style: TextStyle(
                              color: colors.ink2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.push('/settings'),
                          child: const Text('修改'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TravelSpacing.xl),
                  FilledButton(
                    onPressed: _canSave ? _save : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TravelRadii.tile),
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
