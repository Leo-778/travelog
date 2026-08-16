import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/core/month_grouping.dart';

Trip trip(int id, DateTime? updatedAt) =>
    Trip(id: id, title: 'T$id', updatedAt: updatedAt);

void main() {
  group('groupTripsByMonth', () {
    test('groups by local year-month, newest month first', () {
      final trips = [
        trip(1, DateTime(2026, 8, 5)),
        trip(2, DateTime(2026, 7, 20)),
        trip(3, DateTime(2026, 8, 1)),
      ];
      final groups = groupTripsByMonth(trips);
      expect(groups.map((g) => g.label).toList(), ['2026年8月', '2026年7月']);
      // 组内按最后修改时间倒序
      expect(groups.first.trips.map((t) => t.id).toList(), [1, 3]);
    });

    test('label is year + month only (no day)', () {
      final groups = groupTripsByMonth([trip(1, DateTime(2026, 8, 16))]);
      expect(groups.single.label, '2026年8月');
    });

    test('cross-year ordering', () {
      final trips = [
        trip(1, DateTime(2025, 12, 31)),
        trip(2, DateTime(2026, 1, 1)),
      ];
      final groups = groupTripsByMonth(trips);
      expect(groups.map((g) => g.label).toList(), ['2026年1月', '2025年12月']);
    });

    test('empty input', () {
      expect(groupTripsByMonth(const <Trip>[]), isEmpty);
    });

    test('null updatedAt falls to earliest group', () {
      final groups = groupTripsByMonth([trip(1, null)]);
      expect(groups.single.label, '1970年1月');
    });
  });
}
