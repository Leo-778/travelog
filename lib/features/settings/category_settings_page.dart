/// 分类管理页：点击分类可修改图标与颜色；自定义分类可增删、隐藏。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models.dart';
import '../../shared/app_icon.dart';
import '../../shared/icon_picker.dart';
import '../../ui/components/travel_page_header.dart';
import '../../ui/foundation/travel_tokens.dart';

/// 分类颜色盘（编辑与新建分类共用）。
const categoryColorPalette = <String>[
  '#4F8EF7',
  '#8B5CF6',
  '#EC4899',
  '#EF4444',
  '#F97316',
  '#F59E0B',
  '#84CC16',
  '#10B981',
  '#14B8A6',
  '#06B6D4',
  '#0EA5E9',
  '#6366F1',
  '#A855F7',
  '#64748B',
  '#94A3B8',
  '#A16207',
  '#78716C',
  '#92400E',
  '#0F766E',
  '#1D4ED8',
  '#7C3AED',
  '#BE123C',
  '#C2410C',
  '#15803D',
];

Color _hexColor(String hex) {
  final s = hex.replaceFirst('#', '');
  if (s.length != 6) return Colors.blueGrey;
  return Color(int.parse(s, radix: 16) | 0xFF000000);
}

class CategorySettingsPage extends ConsumerWidget {
  const CategorySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    final colors = appColors(context);
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          children: [
            TravelPageHeader(
              title: '分类管理',
              eyebrow: 'EXPENSE VOCABULARY',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: categoriesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('加载失败：$e')),
                data: (categories) {
                  final tops = categories
                      .where((c) => c.parentId == null)
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      TravelSpacing.md,
                      TravelSpacing.xs,
                      TravelSpacing.md,
                      96,
                    ),
                    children: [
                      Text(
                        '点分类可改图标和颜色；系统预设不可改名/删除；自定义分类被账目使用时需先隐藏',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.ink3,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: TravelSpacing.sm),
                      for (final top in tops)
                        _CategoryTile(
                          category: top,
                          children: categories
                              .where((c) => c.parentId == top.id)
                              .toList(),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddTopDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('新分类'),
      ),
    );
  }
}

Future<void> _showAddTopDialog(BuildContext context, WidgetRef ref) async {
  final nameController = TextEditingController();
  var icon = '🏷️';
  var color = categoryColorPalette.first;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '新建一级分类',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(labelText: '名称'),
              ),
              const SizedBox(height: 12),
              _IconRow(
                icon: icon,
                onPick: () async {
                  final picked = await showIconPicker(context, initial: icon);
                  if (picked != null) setState(() => icon = picked);
                },
              ),
              const SizedBox(height: 12),
              _ColorGrid(
                selected: color,
                onSelect: (hex) => setState(() => color = hex),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('取消'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('创建'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final name = nameController.text.trim();
  nameController.dispose();
  if (ok != true) return;
  if (name.isEmpty) return;
  await ref.read(categoryRepositoryProvider).addTop(name, icon, color: color);
  ref.invalidate(categoriesProvider);
}

Future<void> _showAddChildDialog(
  BuildContext context,
  WidgetRef ref,
  Category parent,
) async {
  final nameController = TextEditingController();
  var icon = '🏷️';
  var color = parent.color.isEmpty ? categoryColorPalette.first : parent.color;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '「${parent.name}」的子分类',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(labelText: '名称'),
              ),
              const SizedBox(height: 12),
              _IconRow(
                icon: icon,
                onPick: () async {
                  final picked = await showIconPicker(context, initial: icon);
                  if (picked != null) setState(() => icon = picked);
                },
              ),
              const SizedBox(height: 12),
              _ColorGrid(
                selected: color,
                onSelect: (hex) => setState(() => color = hex),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('取消'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('创建'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final name = nameController.text.trim();
  nameController.dispose();
  if (ok == true && name.isNotEmpty) {
    await ref
        .read(categoryRepositoryProvider)
        .addChild(parent.id, name, icon: icon, color: color);
    ref.invalidate(categoriesProvider);
  }
}

/// 编辑分类：名称（自定义可改）/ 图标 / 颜色 / 隐藏 / 删除。
/// 弹层内保存/删除并刷新列表；取消则无操作。
Future<void> _showEditSheet(
  BuildContext context,
  WidgetRef ref,
  Category category,
) async {
  final repo = ref.read(categoryRepositoryProvider);
  final nameController = TextEditingController(text: category.name);
  var icon = category.icon;
  var color = category.color.isEmpty
      ? categoryColorPalette.first
      : category.color;
  var hidden = category.isHidden;

  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '编辑「${category.name}」',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                enabled: !category.isSystem,
                decoration: InputDecoration(
                  labelText: '名称',
                  border: const OutlineInputBorder(),
                  helperText: category.isSystem ? '系统预设名称不可修改' : null,
                ),
              ),
              const SizedBox(height: 16),
              _IconRow(
                icon: icon,
                size: 36,
                onPick: () async {
                  final picked = await showIconPicker(context, initial: icon);
                  if (picked != null) setState(() => icon = picked);
                },
              ),
              const SizedBox(height: 16),
              Text('颜色', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 8),
              _ColorGrid(
                selected: color,
                onSelect: (hex) => setState(() => color = hex),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '隐藏该分类',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Switch(
                    value: hidden,
                    onChanged: (v) => setState(() => hidden = v),
                    activeTrackColor: appColors(context).accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!category.isSystem) ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => Navigator.of(context).pop('delete'),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('删除分类'),
                    ),
                    const Spacer(),
                  ],
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop('save'),
                    child: const Text('保存'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  if (result == 'save') {
    await repo.update(
      category.id,
      name: category.isSystem ? null : nameController.text.trim(),
      icon: icon,
      color: color,
      isHidden: hidden,
    );
    ref.invalidate(categoriesProvider);
  } else if (result == 'delete') {
    final ok = await repo.deleteCustom(category.id);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('该分类已被账目使用，无法删除；可改为隐藏')));
    }
    ref.invalidate(categoriesProvider);
  }
}

class _CategoryTile extends ConsumerStatefulWidget {
  const _CategoryTile({required this.category, required this.children});

  final Category category;
  final List<Category> children;

  @override
  ConsumerState<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends ConsumerState<_CategoryTile> {
  bool _expanded = false;

  Category get category => widget.category;
  List<Category> get children => widget.children;

  /// 自定义操作面板（替代原生 PopupMenuButton 下拉）。
  Future<void> _showActions() async {
    final repo = ref.read(categoryRepositoryProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                '「${category.name}」',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            _CatActionRow(
              icon: Icons.edit_outlined,
              label: '编辑图标与颜色',
              onTap: () => Navigator.of(context).pop('edit'),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _CatActionRow(
              icon: Icons.add_circle_outline,
              label: '添加子分类',
              onTap: () => Navigator.of(context).pop('addChild'),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            _CatActionRow(
              icon: category.isHidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              label: category.isHidden ? '显示' : '隐藏',
              onTap: () => Navigator.of(context).pop('hide'),
            ),
            if (!category.isSystem) ...[
              const Divider(height: 1, indent: 20, endIndent: 20),
              _CatActionRow(
                icon: Icons.delete_outline,
                label: '删除',
                color: Theme.of(context).colorScheme.error,
                onTap: () => Navigator.of(context).pop('delete'),
              ),
            ],
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'edit':
        await _showEditSheet(context, ref, category);
      case 'addChild':
        await _showAddChildDialog(context, ref, category);
      case 'hide':
        await repo.setHidden(category.id, !category.isHidden);
        ref.invalidate(categoriesProvider);
      case 'delete':
        final ok = await repo.deleteCustom(category.id);
        if (!ok && mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('该分类已被账目使用，无法删除；可改为隐藏')));
        }
        ref.invalidate(categoriesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = appColors(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 13, 4, 13),
              child: Row(
                children: [
                  AppIcon(emoji: category.icon, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: category.isHidden ? theme.disabledColor : c.ink,
                      ),
                    ),
                  ),
                  if (category.isHidden)
                    Text('已隐藏', style: TextStyle(fontSize: 11, color: c.ink3)),
                  IconButton(
                    tooltip: '操作',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.more_horiz, size: 20, color: c.ink3),
                    onPressed: _showActions,
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      size: 20,
                      color: c.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final child in children)
                    InkWell(
                      onTap: () => _showEditSheet(context, ref, child),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 24,
                          right: 12,
                          top: 10,
                          bottom: 10,
                        ),
                        child: Row(
                          children: [
                            AppIcon(emoji: child.icon, size: 18),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                child.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: child.isHidden
                                      ? theme.disabledColor
                                      : c.ink,
                                ),
                              ),
                            ),
                            if (child.isHidden)
                              Text(
                                '已隐藏',
                                style: TextStyle(fontSize: 11, color: c.ink3),
                              ),
                            const SizedBox(width: 10),
                            Icon(Icons.edit_outlined, size: 16, color: c.ink3),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 分类操作面板行。
class _CatActionRow extends StatelessWidget {
  const _CatActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final col = color ?? appColors(context).ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: col),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: col,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 编辑面板里的图标行：当前图标 + 更换按钮。
class _IconRow extends StatelessWidget {
  const _IconRow({required this.icon, required this.onPick, this.size = 28});

  final String icon;
  final VoidCallback onPick;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppIcon(emoji: icon, size: size),
        const SizedBox(width: 12),
        Expanded(
          child: Text('图标', style: Theme.of(context).textTheme.bodyMedium),
        ),
        TextButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.auto_awesome_outlined, size: 16),
          label: const Text('更换图标'),
        ),
      ],
    );
  }
}

/// 颜色盘：圆形色块，选中加勾。
class _ColorGrid extends StatelessWidget {
  const _ColorGrid({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final hex in categoryColorPalette)
          InkWell(
            key: ValueKey('color-$hex'),
            borderRadius: BorderRadius.circular(18),
            onTap: () => onSelect(hex),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _hexColor(hex),
                shape: BoxShape.circle,
                border: selected == hex
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 3,
                      )
                    : null,
              ),
              child: selected == hex
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }
}
