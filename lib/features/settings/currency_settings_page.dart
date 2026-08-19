/// 货币管理页：启用/停用货币（记账与选本币时只显示启用的）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../shared/currency_picker.dart';
import '../../ui/components/travel_page_header.dart';
import '../../ui/foundation/travel_tokens.dart';

class CurrencySettingsPage extends ConsumerWidget {
  const CurrencySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledCurrenciesProvider);

    final colors = appColors(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            TravelPageHeader(
              title: '货币管理',
              eyebrow: 'CURRENCY TOOLKIT',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  TravelSpacing.md,
                  TravelSpacing.xs,
                  TravelSpacing.md,
                  96,
                ),
                children: [
                  Text(
                    '记账和选择本币时只显示这里启用的货币；人民币默认保留',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.ink3,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: TravelSpacing.sm),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(TravelRadii.tile),
                    ),
                    child: Column(
                      children: [
                        for (
                          var index = 0;
                          index < enabled.length;
                          index++
                        ) ...[
                          if (index > 0) Divider(height: 1, color: colors.line),
                          _CurrencyRow(
                            code: enabled[index],
                            onRemove: enabled[index] == 'CNY'
                                ? null
                                : () async {
                                    final current = ref.read(
                                      enabledCurrenciesProvider,
                                    );
                                    await saveEnabledCurrencies(
                                      ref,
                                      current
                                          .where((c) => c != enabled[index])
                                          .toList(),
                                    );
                                  },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCurrency(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('添加货币'),
      ),
    );
  }

  /// 全球币种库中选择（可搜国家名），加入启用列表。
  Future<void> _addCurrency(BuildContext context, WidgetRef ref) async {
    final enabled = ref.read(enabledCurrenciesProvider);
    final code = await showCurrencyPicker(
      context,
      excludeCodes: enabled,
      title: '添加货币',
    );
    if (code == null) return;
    await saveEnabledCurrencies(ref, [...enabled, code]);
  }
}

class _CurrencyRow extends StatelessWidget {
  const _CurrencyRow({required this.code, required this.onRemove});

  final String code;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TravelSpacing.md,
        TravelSpacing.xs,
        TravelSpacing.xs,
        TravelSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(TravelRadii.control),
            ),
            child: Text(
              code.substring(0, 1),
              style: TextStyle(
                color: colors.accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: TravelSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  currencyLabel(code),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (countryLabel(code).isNotEmpty)
                  Text(
                    countryLabel(code),
                    style: TextStyle(fontSize: 12, color: colors.ink3),
                  ),
              ],
            ),
          ),
          if (onRemove == null)
            Text('默认保留', style: TextStyle(fontSize: 12, color: colors.ink3))
          else
            IconButton(
              tooltip: '删除 ${currencyLabel(code)}',
              icon: Icon(Icons.delete_outline, color: colors.ink3),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
