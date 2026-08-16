import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/grouping.dart';
import 'package:travelog/core/models.dart';

Expense e(int id, DateTime utc, int myShare, {int tz = 480}) => Expense(
      id: id,
      tripId: 1,
      categoryId: 1,
      amountMinor: myShare,
      currency: 'CNY',
      exchangeRate: 1,
      totalBaseMinor: myShare,
      myShareMinor: myShare,
      splitMode: SplitMode.solo,
      occurredAtUtc: utc,
      tzOffsetMinutes: tz,
    );

void main() {
  final start = DateTime(2025, 12, 20);
  final end = DateTime(2025, 12, 27);

  group('groupByDay', () {
    test('groups by local date with Day labels and subtotals', () {
      final expenses = [
        e(1, DateTime.utc(2025, 12, 18, 10), 30000), // 出发前
        e(2, DateTime.utc(2025, 12, 20, 2), 10000), // Day 1 当地 10:00
        e(3, DateTime.utc(2025, 12, 20, 5), 20000), // Day 1
        e(4, DateTime.utc(2025, 12, 21, 3), 50000), // Day 2
        e(5, DateTime.utc(2025, 12, 28, 8), 40000), // 返程后
      ];
      final groups = groupByDay(expenses, tripStart: start, tripEnd: end);

      expect(groups.length, 4);
      expect(groups[0].label, '出发前');
      expect(groups[1].label, 'Day 1');
      expect(groups[1].totalMinor, 30000);
      expect(groups[1].expenses.length, 2);
      expect(groups[2].label, 'Day 2');
      expect(groups[3].label, '返程后');
    });

    test('timezone: UTC 23:30 at +8 lands on the next local day', () {
      final expenses = [e(1, DateTime.utc(2025, 12, 19, 23, 30), 100)];
      final groups = groupByDay(expenses, tripStart: start, tripEnd: end);
      expect(groups.single.label, 'Day 1');
      expect(groups.single.localDate, DateTime(2025, 12, 20));
    });

    test('sorts ascending by date', () {
      final expenses = [
        e(2, DateTime.utc(2025, 12, 22, 10), 1),
        e(1, DateTime.utc(2025, 12, 20, 10), 1),
      ];
      final groups = groupByDay(expenses, tripStart: start, tripEnd: end);
      expect(groups.first.localDate, DateTime(2025, 12, 20));
      expect(groups.last.localDate, DateTime(2025, 12, 22));
    });

    test('no trip dates -> plain date groups without Day labels', () {
      final expenses = [e(1, DateTime.utc(2025, 12, 20, 2), 100)];
      final groups = groupByDay(expenses);
      expect(groups.single.label, isNull);
      expect(groups.single.localDate, DateTime(2025, 12, 20));
    });

    test('empty input -> empty result', () {
      expect(groupByDay([], tripStart: start, tripEnd: end), isEmpty);
    });
  });
}
