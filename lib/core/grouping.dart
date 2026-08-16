/// 账目按天分组（旅行当地时间 + Day 标签）。
library;

import 'models.dart';

/// 一天的账目分组。
class DayGroup {
  DayGroup({
    required this.localDate,
    this.label,
    required this.totalMinor,
    required this.expenses,
  });

  /// 旅行当地日期（date-only）
  final DateTime localDate;

  /// Day 标签："Day N" / "出发前" / "返程后"；旅行未设日期时为 null
  final String? label;

  /// 当日小计（我的份额口径，分）
  final int totalMinor;

  final List<Expense> expenses;
}

/// 按旅行当地日期分组，升序排列。
///
/// [tripStart] / [tripEnd] 为旅行起止日期（date-only，当地日期语义）；
/// 任一为 null 时不生成 Day 标签。
List<DayGroup> groupByDay(
  List<Expense> expenses, {
  DateTime? tripStart,
  DateTime? tripEnd,
}) {
  final start = _dateOnly(tripStart);
  final end = _dateOnly(tripEnd);

  final byDate = <DateTime, List<Expense>>{};
  for (final expense in expenses) {
    final localDate = _localDateOf(expense);
    byDate.putIfAbsent(localDate, () => []).add(expense);
  }

  final dates = byDate.keys.toList()..sort();
  return [
    for (final date in dates)
      DayGroup(
        localDate: date,
        label: _labelFor(date, start, end),
        totalMinor: byDate[date]!
            .fold<int>(0, (sum, e) => sum + e.myShareMinor),
        expenses: List.unmodifiable(byDate[date]!),
      ),
  ];
}

DateTime _localDateOf(Expense expense) {
  final local =
      expense.occurredAtUtc.add(Duration(minutes: expense.tzOffsetMinutes));
  return DateTime(local.year, local.month, local.day);
}

DateTime? _dateOnly(DateTime? d) =>
    d == null ? null : DateTime(d.year, d.month, d.day);

String? _labelFor(DateTime date, DateTime? start, DateTime? end) {
  if (start == null || end == null) return null;
  if (date.isBefore(start)) return '出发前';
  if (date.isAfter(end)) return '返程后';
  return 'Day ${date.difference(start).inDays + 1}';
}
