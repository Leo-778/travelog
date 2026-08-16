import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/csv_export.dart';
import 'package:travelog/core/models.dart';

void main() {
  final categories = <int, Category>{
    1: const Category(id: 1, name: '餐饮', color: '#F59E0B', isSystem: true),
    2: const Category(id: 2, parentId: 1, name: '正餐', icon: '🍜'),
  };

  Expense expense({String note = '晚饭', SplitMode mode = SplitMode.solo}) =>
      Expense(
        id: 1,
        tripId: 1,
        categoryId: 2,
        amountMinor: 4800,
        currency: 'JPY',
        exchangeRate: 0.05,
        totalBaseMinor: 240,
        myShareMinor: 240,
        splitMode: mode,
        occurredAtUtc: DateTime.utc(2025, 12, 20, 10, 30),
        tzOffsetMinutes: 480,
        note: note,
      );

  test('CSV header has no 分组/日期范围 column (dates removed)', () {
    final csv = buildExpensesCsv(
      expenses: [expense()],
      categories: categories,
    );
    expect(csv, startsWith('\uFEFF'));
    expect(csv.contains('分组'), isFalse);
    expect(csv.contains('日期,'), isTrue);
    expect(csv.contains('餐饮/正餐'), isTrue);
    expect(csv.contains('我独付'), isTrue);
  });

  test('CSV escapes comma in note', () {
    final csv = buildExpensesCsv(
      expenses: [expense(note: '拉面,加蛋')],
      categories: categories,
    );
    expect(csv.contains('"拉面,加蛋"'), isTrue);
  });
}
