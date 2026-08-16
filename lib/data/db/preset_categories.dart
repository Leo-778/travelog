/// 系统预设分类种子数据（PRD F2）。
///
/// 8 个一级分类 + 两级子分类；首次启动时写入 Isar。
/// 预设分类 isSystem = true，不可删除、可隐藏。
library;

/// (一级名称, 图标, 颜色, [子分类...])
class PresetCategorySpec {
  const PresetCategorySpec(this.name, this.icon, this.color, this.children);

  final String name;
  final String icon;
  final String color;
  final List<String> children;
}

const presetCategories = <PresetCategorySpec>[
  PresetCategorySpec('大交通', '✈️', '#4F8EF7', ['机票', '高铁', '火车', '行李托运']),
  PresetCategorySpec('住宿', '🏨', '#8B5CF6', ['酒店', '民宿', '青旅']),
  PresetCategorySpec('材料', '📄', '#64748B', ['签证', '保险', '电话卡/流量包']),
  PresetCategorySpec('餐饮', '🍜', '#F59E0B', ['正餐', '小吃零食', '咖啡饮品']),
  PresetCategorySpec('小交通', '🚕', '#10B981', ['打车', '公交', '地铁', '共享单车']),
  PresetCategorySpec('景点与活动', '🎫', '#EF4444', ['门票', '演出', '一日游', '体验项目']),
  PresetCategorySpec('纪念品', '🎁', '#EC4899', ['纪念品', '购物']),
  PresetCategorySpec('其他', '📦', '#94A3B8', []),
];
