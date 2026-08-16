/// 分类管理页：点击分类可修改图标与颜色；自定义分类可增删、隐藏。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/models.dart';
import '../../shared/app_icon.dart';
import '../../shared/icon_picker.dart';

/// 分类颜色盘（编辑与新建分类共用）。
const categoryColorPalette = <String>[
  '#4F8EF7', '#8B5CF6', '#EC4899', '#EF4444', '#F97316', '#F59E0B',
  '#84CC16', '#10B981', '#14B8A6', '#06B6D4', '#0EA5E9', '#6366F1',
  '#A855F7', '#64748B', '#94A3B8', '#A16207', '#78716C', '#92400E',
  '#0F766E', '#1D4ED8', '#7C3AED', '#BE123C', '#C2410C', '#15803D',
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

    return Scaffold(
      appBar: AppBar(title: const Text('分类管理')),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (categories) {
          final tops = categories.where((c) => c.parentId == null).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Text(
                '点分类可改图标和颜色；系统预设不可改名/删除；自定义分类被账目使用时需先隐藏',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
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
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('新建一级分类'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('创建'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final name = nameController.text.trim();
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
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('「${parent.name}」的子分类'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('创建'),
          ),
        ],
      ),
    ),
  );
  if (ok == true && nameController.text.trim().isNotEmpty) {
    await ref.read(categoryRepositoryProvider).addChild(
          parent.id,
          nameController.text.trim(),
          icon: icon,
          color: color,
        );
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
  var color = category.color.isEmpty ? categoryColorPalette.first : category.color;
  var hidden = category.isHidden;

  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '编辑「${category.name}」',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('隐藏该分类'),
                value: hidden,
                onChanged: (v) => setState(() => hidden = v),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('该分类已被账目使用，无法删除；可改为隐藏'),
        ),
      );
    }
    ref.invalidate(categoriesProvider);
  }
}

class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category, required this.children});

  final Category category;
  final List<Category> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(categoryRepositoryProvider);
    final theme = Theme.of(context);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: AppIcon(emoji: category.icon, size: 20),
      title: Text(
        category.name,
        style: TextStyle(
          color: category.isHidden ? theme.disabledColor : null,
        ),
      ),
      subtitle: category.isHidden
          ? const Text('已隐藏', style: TextStyle(fontSize: 12))
          : null,
      trailing: PopupMenuButton<String>(
        onSelected: (value) async {
          if (value == 'edit') {
            await _showEditSheet(context, ref, category);
          } else if (value == 'addChild') {
            await _showAddChildDialog(context, ref, category);
          } else if (value == 'hide') {
            await repo.setHidden(category.id, !category.isHidden);
            ref.invalidate(categoriesProvider);
          } else if (value == 'delete') {
            final ok = await repo.deleteCustom(category.id);
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('该分类已被账目使用，无法删除；可改为隐藏'),
                ),
              );
            }
            ref.invalidate(categoriesProvider);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'edit', child: Text('编辑图标与颜色')),
          const PopupMenuItem(value: 'addChild', child: Text('添加子分类')),
          PopupMenuItem(
            value: 'hide',
            child: Text(category.isHidden ? '显示' : '隐藏'),
          ),
          if (!category.isSystem)
            const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
      children: [
        for (final child in children)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 24, right: 8),
            leading: AppIcon(emoji: child.icon, size: 18),
            title: Text(
              child.name,
              style: TextStyle(
                color: child.isHidden ? theme.disabledColor : null,
              ),
            ),
            subtitle: child.isHidden
                ? const Text('已隐藏', style: TextStyle(fontSize: 11))
                : null,
            trailing: const Icon(Icons.edit_outlined,
                size: 16, color: Colors.grey),
            onTap: () => _showEditSheet(context, ref, child),
          ),
      ],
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
