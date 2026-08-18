/// 货币管理页：启用/停用货币（记账与选本币时只显示启用的）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../shared/currency_picker.dart';

class CurrencySettingsPage extends ConsumerWidget {
  const CurrencySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledCurrenciesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('货币管理')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Text(
            '记账和选择本币时只显示这里启用的货币；人民币默认保留',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final code in enabled)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(currencyLabel(code)),
              subtitle: countryLabel(code).isEmpty
                  ? null
                  : Text(
                      countryLabel(code),
                      style: const TextStyle(fontSize: 12),
                    ),
              trailing: code == 'CNY'
                  ? Text(
                      '默认保留',
                      style: TextStyle(
                        fontSize: 12,
                        color: appColors(context).ink3,
                      ),
                    )
                  : IconButton(
                      tooltip: '删除 ${currencyLabel(code)}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final current = ref.read(enabledCurrenciesProvider);
                        await saveEnabledCurrencies(
                          ref,
                          current.where((c) => c != code).toList(),
                        );
                      },
                    ),
            ),
          const Divider(height: 24),
        ],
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
