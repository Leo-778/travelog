/// Two-level expense category selector used by quick entry.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models.dart';
import '../../shared/app_icon.dart';
import '../../shared/category_icon.dart';
import '../../ui/foundation/travel_tokens.dart';

class ExpenseCategoryPicker extends ConsumerWidget {
  const ExpenseCategoryPicker({
    super.key,
    required this.selectedCategoryId,
    required this.onSelected,
  });

  final int? selectedCategoryId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final tops = categories
        .where((category) => category.parentId == null)
        .toList();
    final selectedMatches = categories.where(
      (category) => category.id == selectedCategoryId,
    );
    final selectedCategory = selectedMatches.isEmpty
        ? null
        : selectedMatches.first;
    final selectedTopId = selectedCategory?.parentId ?? selectedCategoryId;
    final children = selectedTopId == null
        ? const <Category>[]
        : categories
              .where((category) => category.parentId == selectedTopId)
              .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: TravelSpacing.xs,
            crossAxisSpacing: TravelSpacing.xs,
            mainAxisExtent: 88,
          ),
          children: [
            for (final top in tops)
              _CategoryButton(
                key: ValueKey('cat-${top.name}'),
                category: top,
                selected: selectedTopId == top.id,
                onTap: () => onSelected(top.id),
              ),
          ],
        ),
        if (children.isNotEmpty) ...[
          const SizedBox(height: TravelSpacing.sm),
          Wrap(
            spacing: TravelSpacing.xs,
            runSpacing: TravelSpacing.xs,
            children: [
              for (final child in children)
                _SubCategoryChip(
                  category: child,
                  selected: selectedCategoryId == child.id,
                  onTap: () => onSelected(child.id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      selected: selected,
      label: category.name,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 42,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : TravelMotion.control,
              width: TravelTouch.minimum,
              height: TravelTouch.minimum,
              decoration: BoxDecoration(
                color: selected ? colors.accentSoft : colors.surface2,
                borderRadius: BorderRadius.circular(TravelRadii.tile),
                border: Border.all(
                  color: selected ? colors.accent : colors.line,
                  width: selected ? 1.5 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: CategoryIcon(
                category: category,
                size: 25,
                selected: selected,
              ),
            ),
            const SizedBox(height: TravelSpacing.xxs),
            Text(
              category.name,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? colors.accent : colors.ink2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _SubCategoryChip extends StatelessWidget {
  const _SubCategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.accentSoft : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.control),
          side: BorderSide(color: selected ? colors.accent : colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: TravelTouch.minimum),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TravelSpacing.sm,
                vertical: TravelSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (category.icon.isNotEmpty) ...[
                    AppIcon(emoji: category.icon, size: 15),
                    const SizedBox(width: TravelSpacing.xxs),
                  ],
                  Text(
                    category.name,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? colors.accent : colors.ink2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
