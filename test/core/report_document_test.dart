import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/core/report_document.dart';

void main() {
  final categories = <int, Category>{
    1: const Category(id: 1, name: '餐饮', icon: '🍜', color: '#F59E0B'),
    2: const Category(
      id: 2,
      parentId: 1,
      name: '正餐',
      icon: '🍚',
      color: '#F59E0B',
    ),
    3: const Category(id: 3, name: '住宿', icon: '🏨', color: '#8B5CF6'),
  };
  final trip = const Trip(id: 1, title: '东京漫游');
  final expenses = <Expense>[
    Expense(
      id: 1,
      tripId: 1,
      categoryId: 2,
      amountMinor: 100000,
      currency: 'JPY',
      exchangeRate: 0.05,
      totalBaseMinor: 5000,
      myShareMinor: 2500,
      splitMode: SplitMode.equal,
      occurredAtUtc: DateTime.utc(2026, 8, 1, 4),
      note: '寿司',
      tzOffsetMinutes: 540,
    ),
    Expense(
      id: 2,
      tripId: 1,
      categoryId: 3,
      amountMinor: 60000,
      currency: 'CNY',
      exchangeRate: 1,
      totalBaseMinor: 60000,
      myShareMinor: 60000,
      splitMode: SplitMode.solo,
      occurredAtUtc: DateTime.utc(2026, 8, 2, 4),
      tzOffsetMinutes: 540,
    ),
    Expense(
      id: 3,
      tripId: 1,
      categoryId: 999,
      amountMinor: 800,
      currency: 'CNY',
      exchangeRate: 1,
      totalBaseMinor: 800,
      myShareMinor: 800,
      splitMode: SplitMode.solo,
      occurredAtUtc: DateTime.utc(2026, 8, 3, 4),
      tzOffsetMinutes: 540,
    ),
  ];

  test('report document keeps every category and every line item', () {
    final document = buildReportDocument(
      trip: trip,
      expenses: expenses,
      categories: categories,
      baseCurrency: 'CNY',
    );

    expect(document.myShareTotalMinor, 63300);
    expect(document.billTotalMinor, 65800);
    expect(document.expenseCount, 3);
    expect(document.dayCount, 3);
    expect(document.categories.map((category) => category.name), [
      '住宿',
      '餐饮',
      '未分类',
    ]);
    expect(
      document.categoryGroups.expand((group) => group.items).length,
      expenses.length,
    );
    expect(
      document.categoryGroups
          .singleWhere((group) => group.name == '餐饮')
          .items
          .single
          .actualCategoryName,
      '正餐',
    );
  });

  test('line items retain local time, foreign currency and split fields', () {
    final document = buildReportDocument(
      trip: trip,
      expenses: expenses,
      categories: categories,
      baseCurrency: 'CNY',
    );
    final sushi = document.categoryGroups
        .singleWhere((group) => group.name == '餐饮')
        .items
        .single;

    expect(sushi.localOccurredAt, DateTime(2026, 8, 1, 13));
    expect(sushi.originalCurrency, 'JPY');
    expect(sushi.originalAmountMinor, 100000);
    expect(sushi.baseAmountMinor, 5000);
    expect(sushi.myShareMinor, 2500);
    expect(sushi.splitMode, SplitMode.equal);
    expect(sushi.note, '寿司');
  });

  test('image summary contains no line-item API', () {
    final document = buildReportDocument(
      trip: trip,
      expenses: expenses,
      categories: categories,
      baseCurrency: 'CNY',
    );

    expect(document.imageSummary.categories.length, 3);
    expect(
      document.imageSummary.categories.every((c) => c.valueMinor > 0),
      isTrue,
    );
    expect(document.imageSummary.expenseCount, 3);
  });
}
