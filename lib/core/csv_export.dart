/// CSV 导出（UTF-8 BOM，Excel 直接打开不乱码）。
library;

import '../core/models.dart';
import '../core/money_format.dart';

String buildExpensesCsv({
  required List<Expense> expenses,
  required Map<int, Category> categories,
}) {
  final buf = StringBuffer('\uFEFF');
  buf.writeln(
    '日期,分类,备注,原币种,原币金额,汇率,本币总额,我的份额,分摊模式',
  );
  for (final e in expenses) {
    final local = e.occurredAtUtc.add(Duration(minutes: e.tzOffsetMinutes));
    final date = '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final category = categories[e.categoryId];
    final categoryName = category == null
        ? '未分类'
        : category.parentId == null
            ? category.name
            : '${categories[category.parentId]?.name ?? ''}/${category.name}';

    buf.writeln([
      _escape(date),
      _escape(categoryName),
      _escape(e.note ?? ''),
      _escape(e.currency),
      formatMinor(e.amountMinor),
      formatRate(e.exchangeRate),
      formatMinor(e.totalBaseMinor),
      formatMinor(e.myShareMinor),
      switch (e.splitMode) {
        SplitMode.solo => '我独付',
        SplitMode.equal => '均摊',
        SplitMode.custom => '自定义',
      },
    ].join(','));
  }
  return buf.toString();
}

String _escape(String field) {
  if (field.contains(',') || field.contains('"') || field.contains('\n')) {
    return '"${field.replaceAll('"', '""')}"';
  }
  return field;
}
