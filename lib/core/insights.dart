/// Deterministic, UI-independent trip insight calculations.
library;

import 'models.dart';

enum InsightScope { myShare, billTotal }

class InsightCategory {
  const InsightCategory({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.color,
    required this.valueMinor,
  });

  /// `null` represents all missing or deleted categories merged together.
  final int? categoryId;
  final String name;
  final String icon;
  final String color;
  final int valueMinor;
}

class InsightDay {
  const InsightDay({required this.date, required this.valueMinor});

  final DateTime date;
  final int valueMinor;
}

class InsightSnapshot {
  const InsightSnapshot({
    required this.scope,
    required this.totalMinor,
    required this.categories,
    required this.days,
    required this.highestExpense,
    required this.highestExpenseValueMinor,
    required this.highestDay,
    required this.dailyAverageMinor,
    required this.summaryText,
  });

  final InsightScope scope;
  final int totalMinor;
  final List<InsightCategory> categories;
  final List<InsightDay> days;
  final Expense? highestExpense;
  final int highestExpenseValueMinor;
  final InsightDay? highestDay;
  final int dailyAverageMinor;
  final String summaryText;
}

InsightSnapshot buildInsightSnapshot({
  required List<Expense> expenses,
  required Map<int, Category> categories,
  required InsightScope scope,
}) {
  if (expenses.isEmpty) {
    return InsightSnapshot(
      scope: scope,
      totalMinor: 0,
      categories: const [],
      days: const [],
      highestExpense: null,
      highestExpenseValueMinor: 0,
      highestDay: null,
      dailyAverageMinor: 0,
      summaryText: '还没有足够的账目生成洞察',
    );
  }

  int valueOf(Expense expense) => scope == InsightScope.myShare
      ? expense.myShareMinor
      : expense.totalBaseMinor;

  final valuesByTopCategory = <int?, int>{};
  final valuesByDay = <DateTime, int>{};
  Expense? highestExpense;
  var highestExpenseValue = -1;
  var total = 0;

  for (final expense in expenses) {
    final value = valueOf(expense);
    total += value;
    if (value > highestExpenseValue) {
      highestExpense = expense;
      highestExpenseValue = value;
    }

    final topCategoryId = _topCategoryId(expense.categoryId, categories);
    valuesByTopCategory[topCategoryId] =
        (valuesByTopCategory[topCategoryId] ?? 0) + value;

    final local = expense.occurredAtUtc.add(
      Duration(minutes: expense.tzOffsetMinutes),
    );
    final day = DateTime(local.year, local.month, local.day);
    valuesByDay[day] = (valuesByDay[day] ?? 0) + value;
  }

  final categoryEntries =
      <InsightCategory>[
        for (final entry in valuesByTopCategory.entries)
          if (entry.value > 0)
            InsightCategory(
              categoryId: entry.key,
              name: entry.key == null
                  ? '未分类'
                  : categories[entry.key]?.name ?? '未分类',
              icon: entry.key == null
                  ? '📦'
                  : categories[entry.key]?.icon ?? '📦',
              color: entry.key == null
                  ? '#756D64'
                  : categories[entry.key]?.color ?? '#756D64',
              valueMinor: entry.value,
            ),
      ]..sort((a, b) {
        final byValue = b.valueMinor.compareTo(a.valueMinor);
        return byValue != 0 ? byValue : a.name.compareTo(b.name);
      });

  final dayEntries = <InsightDay>[
    for (final entry in valuesByDay.entries)
      InsightDay(date: entry.key, valueMinor: entry.value),
  ]..sort((a, b) => a.date.compareTo(b.date));
  InsightDay? highestDay;
  for (final day in dayEntries) {
    if (highestDay == null || day.valueMinor > highestDay.valueMinor) {
      highestDay = day;
    }
  }

  final top = categoryEntries.firstOrNull;
  final topPercent = top == null || total <= 0
      ? 0
      : (top.valueMinor * 100 / total).round();

  return InsightSnapshot(
    scope: scope,
    totalMinor: total,
    categories: categoryEntries,
    days: dayEntries,
    highestExpense: highestExpense,
    highestExpenseValueMinor: highestExpenseValue.clamp(0, 1 << 62),
    highestDay: highestDay,
    dailyAverageMinor: dayEntries.isEmpty ? 0 : total ~/ dayEntries.length,
    summaryText: top == null
        ? '这趟旅行暂时没有可统计的开销'
        : '这趟旅行花得最多的是${top.name}，占全部开销的$topPercent%',
  );
}

int? _topCategoryId(int categoryId, Map<int, Category> categories) {
  var current = categories[categoryId];
  if (current == null) return null;
  var hops = 0;
  while (current!.parentId != null && hops < 10) {
    final parent = categories[current.parentId];
    if (parent == null) return null;
    current = parent;
    hops++;
  }
  return current.id;
}
