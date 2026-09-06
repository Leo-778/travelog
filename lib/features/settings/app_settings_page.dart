/// App 设置入口页：分组列表 → 各二级设置页。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../shared/currency_picker.dart';
import '../../ui/components/travel_page_header.dart';
import '../../ui/foundation/travel_tokens.dart';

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
    final defaultCurrency = ref.watch(defaultCurrencyProvider);
    final colors = appColors(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            TravelPageHeader(
              title: '设置',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  TravelSpacing.md,
                  TravelSpacing.xs,
                  TravelSpacing.md,
                  TravelSpacing.xxl,
                ),
                children: [
                  _Group(
                    children: [
                      _Entry(
                        icon: Icons.contrast,
                        title: '外观',
                        subtitle: switch (ref.watch(appearanceProvider)) {
                          ThemeMode.system => '跟随系统',
                          ThemeMode.light => '浅色',
                          ThemeMode.dark => '深色',
                        },
                        onTap: () async {
                          final mode = await showModalBottomSheet<ThemeMode>(
                            context: context,
                            showDragHandle: true,
                            builder: (context) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final mode in ThemeMode.values)
                                    ListTile(
                                      title: Text(switch (mode) {
                                        ThemeMode.system => '跟随系统',
                                        ThemeMode.light => '浅色',
                                        ThemeMode.dark => '深色',
                                      }),
                                      trailing:
                                          ref.read(appearanceProvider) == mode
                                          ? const Icon(Icons.check)
                                          : null,
                                      onTap: () => Navigator.pop(context, mode),
                                    ),
                                ],
                              ),
                            ),
                          );
                          if (mode != null && context.mounted) {
                            await saveAppearance(ref, mode);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: TravelSpacing.md),
                  _Group(
                    children: [
                      _Entry(
                        icon: Icons.currency_exchange,
                        title: '默认币种',
                        subtitle: currencyLabel(defaultCurrency),
                        onTap: () => _pickDefaultCurrency(context, ref),
                      ),
                      _Entry(
                        icon: Icons.category_outlined,
                        title: '分类管理',
                        onTap: () => context.push('/settings/categories'),
                      ),
                      _Entry(
                        icon: Icons.language,
                        title: '货币管理',
                        onTap: () => context.push('/settings/currencies'),
                      ),
                    ],
                  ),
                  const SizedBox(height: TravelSpacing.md),
                  _Group(
                    children: [
                      _Entry(
                        icon: Icons.info_outline,
                        title: '关于旅账',
                        onTap: () => context.push('/settings/about'),
                      ),
                    ],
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

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: c.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12, color: c.ink3),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: c.ink3),
          ],
        ),
      ),
    );
  }
}
