import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/core/stats.dart';

Category cat(int id, {int? parent}) => Category(
      id: id,
      parentId: parent,
      name: '$id',
      icon: '',
      color: '',
      isSystem: true,
      isHidden: false,
      orderIndex: 0,
    );

Expense ex(int categoryId, int my, int total) => Expense(
      id: categoryId * 100 + my,
      tripId: 1,
      categoryId: categoryId,
      amountMinor: total,
      currency: 'CNY',
      exchangeRate: 1,
      totalBaseMinor: total,
      myShareMinor: my,
      splitMode: SplitMode.solo,
      occurredAtUtc: DateTime.utc(2025, 12, 20),
      tzOffsetMinutes: 480,
    );

void main() {
  final categories = {
    1: cat(1), // food
    2: cat(2), // hotel
    3: cat(3), // transit
    4: cat(4, parent: 3), // flight -> transit
  };

  group('categorySummary', () {
    test('aggregates both my-share and bill-total scopes', () {
      final expenses = [
        ex(1, 100, 400), // 4 人聚餐，我 100，总额 400
        ex(2, 500, 500),
        ex(1, 50, 50),
      ];
      final s = categorySummary(expenses, categories);

      expect(s.myShareByCategory, {1: 150, 2: 500});
      expect(s.totalByCategory, {1: 450, 2: 500});
      expect(s.myShareTotal, 650);
      expect(s.totalBaseTotal, 950);
    });

    test('subcategory rolls up to its parent', () {
      final expenses = [
        ex(4, 200, 200), // 机票 -> 大交通
        ex(3, 30, 30),
      ];
      final s = categorySummary(expenses, categories);
      expect(s.myShareByCategory, {3: 230});
    });

    test('empty input -> empty aggregates and zero totals', () {
      final s = categorySummary([], categories);
      expect(s.myShareByCategory, isEmpty);
      expect(s.totalByCategory, isEmpty);
      expect(s.myShareTotal, 0);
      expect(s.totalBaseTotal, 0);
    });

    test('unknown category id falls back to itself instead of crashing', () {
      final s = categorySummary([ex(999, 10, 10)], categories);
      expect(s.myShareByCategory, {999: 10});
    });
  });
}
