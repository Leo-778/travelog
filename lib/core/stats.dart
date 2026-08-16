/// 分类统计聚合（两级分类归并到一级）。
library;

import 'models.dart';

/// 分类聚合结果。
class CategorySummary {
  CategorySummary({
    required this.myShareByCategory,
    required this.totalByCategory,
    required this.myShareTotal,
    required this.totalBaseTotal,
  });

  /// 一级分类 → 我的份额合计（分）
  final Map<int, int> myShareByCategory;

  /// 一级分类 → 账单总额合计（分）
  final Map<int, int> totalByCategory;

  final int myShareTotal;
  final int totalBaseTotal;
}

/// 按一级分类聚合账目，提供"我的份额"与"账单总额"两种口径。
///
/// 子分类（parentId 非空）自动归并到其一级分类；
/// [categories] 中不存在的分类 id 以自身兜底，不抛错。
CategorySummary categorySummary(
  List<Expense> expenses,
  Map<int, Category> categories,
) {
  final myShare = <int, int>{};
  final totalBase = <int, int>{};
  var myShareTotal = 0;
  var totalBaseTotal = 0;

  for (final expense in expenses) {
    final topId = _topCategoryId(expense.categoryId, categories);
    myShare[topId] = (myShare[topId] ?? 0) + expense.myShareMinor;
    totalBase[topId] = (totalBase[topId] ?? 0) + expense.totalBaseMinor;
    myShareTotal += expense.myShareMinor;
    totalBaseTotal += expense.totalBaseMinor;
  }

  return CategorySummary(
    myShareByCategory: myShare,
    totalByCategory: totalBase,
    myShareTotal: myShareTotal,
    totalBaseTotal: totalBaseTotal,
  );
}

int _topCategoryId(int id, Map<int, Category> categories) {
  var current = categories[id];
  if (current == null) return id;
  var hops = 0;
  while (current!.parentId != null &&
      categories[current.parentId] != null &&
      hops < 10) {
    current = categories[current.parentId];
    hops++;
  }
  return current.id;
}
