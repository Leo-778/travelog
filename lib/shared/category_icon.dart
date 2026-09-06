import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../core/models.dart';
import 'app_icon.dart';

/// 默认大类使用统一线性图标；用户自选的图标仍按原数据呈现。
class CategoryIcon extends StatelessWidget {
  const CategoryIcon({
    super.key,
    required this.category,
    this.size = 24,
    this.selected = false,
  });
  final Category? category;
  final double size;
  final bool selected;
  static const _defaults = <String, (String, IconData)>{
    '大交通': ('✈️', Icons.flight_outlined),
    '住宿': ('🏨', Icons.bed_outlined),
    '材料': ('📄', Icons.description_outlined),
    '餐饮': ('🍜', Icons.restaurant_outlined),
    '小交通': ('🚕', Icons.directions_bus_outlined),
    '景点与活动': ('🎫', Icons.confirmation_number_outlined),
    '纪念品': ('🎁', Icons.shopping_bag_outlined),
    '其他': ('📦', Icons.more_horiz),
  };
  @override
  Widget build(BuildContext context) {
    final spec = _defaults[category?.name];
    if (category?.parentId == null &&
        spec != null &&
        category?.icon == spec.$1) {
      return Icon(
        spec.$2,
        size: size,
        color: selected ? appColors(context).accent : appColors(context).ink2,
      );
    }
    return AppIcon(emoji: category?.icon ?? '', size: size);
  }
}
