import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/insights.dart';
import 'package:travelog/core/models.dart';

Category category(int id, String name, {int? parentId}) => Category(
  id: id,
  parentId: parentId,
  name: name,
  icon: '',
  color: '',
  isSystem: true,
  isHidden: false,
  orderIndex: id,
);

Expense expense(
  int id,
  int categoryId,
  int myShare,
  int total,
  DateTime occurredAt,
) => Expense(
  id: id,
  tripId: 1,
  categoryId: categoryId,
  amountMinor: total,
  currency: 'CNY',
  exchangeRate: 1,
  totalBaseMinor: total,
  myShareMinor: myShare,
  splitMode: SplitMode.solo,
  occurredAtUtc: occurredAt,
  tzOffsetMinutes: 0,
);

void main() {
  final categories = <int, Category>{
    1: category(1, '餐饮'),
    2: category(2, '正餐', parentId: 1),
    3: category(3, '住宿'),
  };
  final expenses = <Expense>[
    expense(1, 2, 1000, 4000, DateTime.utc(2026, 8, 1, 12)),
    expense(2, 3, 5000, 5000, DateTime.utc(2026, 8, 2, 10)),
    expense(3, 999, 1200, 1200, DateTime.utc(2026, 8, 2, 20)),
  ];

  test('snapshot rolls up children and merges all missing categories', () {
    final snapshot = buildInsightSnapshot(
      expenses: expenses,
      categories: categories,
      scope: InsightScope.myShare,
    );

    expect(snapshot.totalMinor, 7200);
    expect(snapshot.categories.map((entry) => (entry.name, entry.valueMinor)), [
      ('住宿', 5000),
      ('未分类', 1200),
      ('餐饮', 1000),
    ]);
    expect(snapshot.summaryText, contains('住宿'));
    expect(snapshot.summaryText, contains('69%'));
  });

  test('bill total scope drives totals, highest expense, day and average', () {
    final snapshot = buildInsightSnapshot(
      expenses: expenses,
      categories: categories,
      scope: InsightScope.billTotal,
    );

    expect(snapshot.totalMinor, 10200);
    expect(snapshot.highestExpense?.id, 2);
    expect(snapshot.highestExpenseValueMinor, 5000);
    expect(snapshot.highestDay?.date, DateTime(2026, 8, 2));
    expect(snapshot.highestDay?.valueMinor, 6200);
    expect(snapshot.dailyAverageMinor, 5100);
    expect(snapshot.days.length, 2);
  });

  test('empty snapshot has a stable zero state', () {
    final snapshot = buildInsightSnapshot(
      expenses: const [],
      categories: categories,
      scope: InsightScope.myShare,
    );

    expect(snapshot.totalMinor, 0);
    expect(snapshot.categories, isEmpty);
    expect(snapshot.highestExpense, isNull);
    expect(snapshot.highestDay, isNull);
    expect(snapshot.dailyAverageMinor, 0);
    expect(snapshot.summaryText, '还没有足够的账目生成洞察');
  });
}
