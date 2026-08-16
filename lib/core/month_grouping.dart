/// 旅行按"年月"自动分组（iOS 备忘录样式，仅年月）。
///
/// 分组键取自旅行的 [Trip.updatedAt]（最后修改时间，本地时区）。
/// 组按时间倒序（最新月份在前），组内最近修改的旅行在前。
library;

import 'models.dart';

/// 一个月份的旅行分组。
class TripMonthGroup {
  TripMonthGroup({
    required this.year,
    required this.month,
    required this.trips,
  });

  final int year;
  final int month;
  final List<Trip> trips;

  /// 分组标题："2026年8月"
  String get label => '$year年$month月';

  /// 组间排序键（年月越大越新）。
  int get sortKey => year * 100 + month;
}

/// 按最后修改时间的本地"年月"分组，最新月份在前。
List<TripMonthGroup> groupTripsByMonth(List<Trip> trips) {
  final byMonth = <int, List<Trip>>{};
  for (final t in trips) {
    final local = (t.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
        .toLocal();
    final key = local.year * 100 + local.month;
    byMonth.putIfAbsent(key, () => []).add(t);
  }

  final keys = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final key in keys)
      TripMonthGroup(
        year: key ~/ 100,
        month: key % 100,
        trips: byMonth[key]!
          ..sort((a, b) {
            final byTime = (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                    a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          }),
      ),
  ];
}
