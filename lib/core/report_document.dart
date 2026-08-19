/// UI-independent data model shared by report previews, image exports and PDF.
library;

import 'dart:collection';

import 'insights.dart';
import 'models.dart';

class ReportDocument {
  const ReportDocument({
    required this.tripTitle,
    required this.destination,
    required this.baseCurrency,
    required this.myShareTotalMinor,
    required this.billTotalMinor,
    required this.expenseCount,
    required this.dayCount,
    required this.summaryText,
    required this.highestExpense,
    required this.highestExpenseValueMinor,
    required this.highestDay,
    required this.dailyAverageMinor,
    required this.categories,
    required this.days,
    required this.categoryGroups,
    required this.imageSummary,
  });

  final String tripTitle;
  final String? destination;
  final String baseCurrency;
  final int myShareTotalMinor;
  final int billTotalMinor;
  final int expenseCount;
  final int dayCount;
  final String summaryText;
  final ReportLineItem? highestExpense;
  final int highestExpenseValueMinor;
  final ReportDaySummary? highestDay;
  final int dailyAverageMinor;
  final List<ReportCategorySummary> categories;
  final List<ReportDaySummary> days;
  final List<ReportCategoryGroup> categoryGroups;
  final ReportImageSummary imageSummary;
}

class ReportCategorySummary {
  const ReportCategorySummary({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.color,
    required this.valueMinor,
    required this.percent,
  });

  final int? categoryId;
  final String name;
  final String icon;
  final String color;
  final int valueMinor;
  final double percent;
}

class ReportDaySummary {
  const ReportDaySummary({required this.date, required this.valueMinor});

  final DateTime date;
  final int valueMinor;
}

class ReportCategoryGroup {
  const ReportCategoryGroup({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.color,
    required this.myShareTotalMinor,
    required this.billTotalMinor,
    required this.items,
  });

  final int? categoryId;
  final String name;
  final String icon;
  final String color;
  final int myShareTotalMinor;
  final int billTotalMinor;
  final List<ReportLineItem> items;
}

class ReportLineItem {
  const ReportLineItem({
    required this.expenseId,
    required this.localOccurredAt,
    required this.actualCategoryName,
    required this.note,
    required this.originalAmountMinor,
    required this.originalCurrency,
    required this.baseAmountMinor,
    required this.myShareMinor,
    required this.splitMode,
  });

  final int expenseId;
  final DateTime localOccurredAt;
  final String actualCategoryName;
  final String? note;
  final int originalAmountMinor;
  final String originalCurrency;
  final int baseAmountMinor;
  final int myShareMinor;
  final SplitMode splitMode;
}

/// Deliberately contains only aggregate values. Image exports never receive
/// line-item collections, even when the PDF document is also in memory.
class ReportImageSummary {
  const ReportImageSummary({
    required this.tripTitle,
    required this.destination,
    required this.baseCurrency,
    required this.myShareTotalMinor,
    required this.billTotalMinor,
    required this.expenseCount,
    required this.dayCount,
    required this.summaryText,
    required this.highestExpenseValueMinor,
    required this.highestDay,
    required this.dailyAverageMinor,
    required this.categories,
    required this.days,
  });

  final String tripTitle;
  final String? destination;
  final String baseCurrency;
  final int myShareTotalMinor;
  final int billTotalMinor;
  final int expenseCount;
  final int dayCount;
  final String summaryText;
  final int highestExpenseValueMinor;
  final ReportDaySummary? highestDay;
  final int dailyAverageMinor;
  final List<ReportCategorySummary> categories;
  final List<ReportDaySummary> days;
}

ReportDocument buildReportDocument({
  required Trip trip,
  required List<Expense> expenses,
  required Map<int, Category> categories,
  required String baseCurrency,
}) {
  final insight = buildInsightSnapshot(
    expenses: expenses,
    categories: categories,
    scope: InsightScope.myShare,
  );
  final billInsight = buildInsightSnapshot(
    expenses: expenses,
    categories: categories,
    scope: InsightScope.billTotal,
  );

  final reportCategories = List<ReportCategorySummary>.unmodifiable([
    for (final category in insight.categories)
      ReportCategorySummary(
        categoryId: category.categoryId,
        name: category.name,
        icon: category.icon,
        color: category.color,
        valueMinor: category.valueMinor,
        percent: insight.totalMinor <= 0
            ? 0
            : category.valueMinor / insight.totalMinor,
      ),
  ]);
  final reportDays = List<ReportDaySummary>.unmodifiable([
    for (final day in insight.days)
      ReportDaySummary(date: day.date, valueMinor: day.valueMinor),
  ]);

  final itemsByTopCategory = <int?, List<ReportLineItem>>{};
  final sourceByExpenseId = <int, ReportLineItem>{};
  for (final expense in expenses) {
    final topCategoryId = _topCategoryId(expense.categoryId, categories);
    final actualCategory = categories[expense.categoryId];
    final shifted = expense.occurredAtUtc.add(
      Duration(minutes: expense.tzOffsetMinutes),
    );
    final item = ReportLineItem(
      expenseId: expense.id,
      localOccurredAt: DateTime(
        shifted.year,
        shifted.month,
        shifted.day,
        shifted.hour,
        shifted.minute,
        shifted.second,
        shifted.millisecond,
        shifted.microsecond,
      ),
      actualCategoryName: actualCategory?.name ?? '未分类',
      note: expense.note,
      originalAmountMinor: expense.amountMinor,
      originalCurrency: expense.currency,
      baseAmountMinor: expense.totalBaseMinor,
      myShareMinor: expense.myShareMinor,
      splitMode: expense.splitMode,
    );
    itemsByTopCategory.putIfAbsent(topCategoryId, () => []).add(item);
    sourceByExpenseId[expense.id] = item;
  }

  final groups = <ReportCategoryGroup>[];
  for (final entry in itemsByTopCategory.entries) {
    final category = entry.key == null ? null : categories[entry.key];
    final items = entry.value
      ..sort((a, b) {
        final byTime = a.localOccurredAt.compareTo(b.localOccurredAt);
        return byTime != 0 ? byTime : a.expenseId.compareTo(b.expenseId);
      });
    groups.add(
      ReportCategoryGroup(
        categoryId: entry.key,
        name: category?.name ?? '未分类',
        icon: category?.icon ?? '📦',
        color: category?.color ?? '#756D64',
        myShareTotalMinor: items.fold(
          0,
          (sum, item) => sum + item.myShareMinor,
        ),
        billTotalMinor: items.fold(
          0,
          (sum, item) => sum + item.baseAmountMinor,
        ),
        items: List.unmodifiable(items),
      ),
    );
  }
  groups.sort((a, b) {
    final byValue = b.myShareTotalMinor.compareTo(a.myShareTotalMinor);
    return byValue != 0 ? byValue : a.name.compareTo(b.name);
  });

  final highestDay = insight.highestDay == null
      ? null
      : ReportDaySummary(
          date: insight.highestDay!.date,
          valueMinor: insight.highestDay!.valueMinor,
        );
  final highestExpense = insight.highestExpense == null
      ? null
      : sourceByExpenseId[insight.highestExpense!.id];
  final imageSummary = ReportImageSummary(
    tripTitle: trip.title,
    destination: trip.destination,
    baseCurrency: baseCurrency,
    myShareTotalMinor: insight.totalMinor,
    billTotalMinor: billInsight.totalMinor,
    expenseCount: expenses.length,
    dayCount: reportDays.length,
    summaryText: insight.summaryText,
    highestExpenseValueMinor: insight.highestExpenseValueMinor,
    highestDay: highestDay,
    dailyAverageMinor: insight.dailyAverageMinor,
    categories: reportCategories,
    days: reportDays,
  );

  return ReportDocument(
    tripTitle: trip.title,
    destination: trip.destination,
    baseCurrency: baseCurrency,
    myShareTotalMinor: insight.totalMinor,
    billTotalMinor: billInsight.totalMinor,
    expenseCount: expenses.length,
    dayCount: reportDays.length,
    summaryText: insight.summaryText,
    highestExpense: highestExpense,
    highestExpenseValueMinor: insight.highestExpenseValueMinor,
    highestDay: highestDay,
    dailyAverageMinor: insight.dailyAverageMinor,
    categories: reportCategories,
    days: reportDays,
    categoryGroups: UnmodifiableListView(groups),
    imageSummary: imageSummary,
  );
}

int? _topCategoryId(int categoryId, Map<int, Category> categories) {
  var current = categories[categoryId];
  if (current == null) return null;

  final visited = <int>{};
  while (current!.parentId != null) {
    if (!visited.add(current.id)) return null;
    final parent = categories[current.parentId];
    if (parent == null) return null;
    current = parent;
  }
  return current.id;
}
