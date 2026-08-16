/// App 设置入口页：分组列表 → 各二级设置页。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/currencies.dart';
import '../../shared/currency_picker.dart';

class AppSettingsPage extends ConsumerWidget {
  const AppSettingsPage({super.key});

  /// 选默认币种：保存偏好，并确保该币种在启用列表中（否则选本币下拉会缺失）。
  Future<void> _pickDefaultCurrency(BuildContext context, WidgetRef ref) async {
    final code = await showCurrencyPicker(context, title: '选择默认币种');
    if (code == null) return;
    final enabled = ref.read(enabledCurrenciesProvider);
    if (!enabled.contains(code)) {
      await saveEnabledCurrencies(ref, [...enabled, code]);
    }
    await saveDefaultCurrency(ref, code);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final defaultCurrency = ref.watch(defaultCurrencyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Group(
            children: [
              _Entry(
                icon: Icons.currency_exchange,
                title: '默认币种',
                subtitle: '新建旅行默认使用 ${currencyLabel(defaultCurrency)}',
                onTap: () => _pickDefaultCurrency(context, ref),
              ),
              _Entry(
                icon: Icons.category_outlined,
                title: '分类管理',
                subtitle: '8 个预设分类，支持自定义',
                onTap: () => context.push('/settings/categories'),
              ),
              _Entry(
                icon: Icons.language,
                title: '货币管理',
                subtitle: '选择记账时可用的货币',
                onTap: () => context.push('/settings/currencies'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Group(
            children: [
              _Entry(
                icon: Icons.info_outline,
                title: '关于旅账',
                subtitle: '版本信息与更新记录',
                onTap: () => context.push('/settings/about'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '旅账 · 一次旅行，一本独立的账',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: Colors.grey.shade500),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: theme.colorScheme.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: onTap,
    );
  }
}
