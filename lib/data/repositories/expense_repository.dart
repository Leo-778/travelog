/// Expense 仓储：账目与分摊明细的 CRUD（事务写入）。
library;

import 'package:sqflite/sqflite.dart';

import '../../core/models.dart';

abstract class ExpenseRepository {
  Future<List<Expense>> getByTrip(int tripId);
  Future<Expense?> getById(int id);
  Future<List<ExpenseSplit>> getSplits(int expenseId);
  Future<int> add(Expense expense, List<ExpenseSplit> splits);
  Future<void> update(Expense expense, List<ExpenseSplit> splits);
  Future<void> delete(int id);
  Future<Map<int, int>> myShareTotalsByTrip();
  Future<int> countByTrip(int tripId);
}

/// SQLite 实现（原生 App）。
class SqlExpenseRepository implements ExpenseRepository {
  SqlExpenseRepository(this._db);

  final Database _db;

  @override
  Future<List<Expense>> getByTrip(int tripId) async {
    final rows = await _db.query(
      'expenses',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'occurred_at ASC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Expense?> getById(int id) async {
    final rows =
        await _db.query('expenses', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  @override
  Future<List<ExpenseSplit>> getSplits(int expenseId) async {
    final rows = await _db.query(
      'splits',
      where: 'expense_id = ?',
      whereArgs: [expenseId],
      orderBy: 'id ASC',
    );
    return rows
        .map((r) => ExpenseSplit(
              id: r['id'] as int,
              expenseId: r['expense_id'] as int,
              memberName: r['member_name'] as String?,
              shareMinor: r['share_minor'] as int,
              isMe: (r['is_me'] as int) == 1,
            ))
        .toList();
  }

  /// 新增账目及其分摊明细（事务），并刷新所属旅行的最后修改时间。
  @override
  Future<int> add(Expense expense, List<ExpenseSplit> splits) async {
    return _db.transaction((txn) async {
      final id = await txn.insert('expenses', _toRow(expense));
      await _insertSplits(txn, id, splits);
      await _touchTrip(txn, expense.tripId);
      return id;
    });
  }

  /// 更新账目并整体替换其分摊明细（事务），并刷新旅行的最后修改时间。
  @override
  Future<void> update(Expense expense, List<ExpenseSplit> splits) async {
    await _db.transaction((txn) async {
      await txn.update(
        'expenses',
        _toRow(expense),
        where: 'id = ?',
        whereArgs: [expense.id],
      );
      await txn.delete(
        'splits',
        where: 'expense_id = ?',
        whereArgs: [expense.id],
      );
      await _insertSplits(txn, expense.id, splits);
      await _touchTrip(txn, expense.tripId);
    });
  }

  /// 删除账目；分摊明细由外键级联删除，并刷新旅行的最后修改时间。
  @override
  Future<void> delete(int id) async {
    final rows = await _db.query(
      'expenses',
      columns: ['trip_id'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return;
    final tripId = rows.first['trip_id'] as int;
    await _db.transaction((txn) async {
      await txn.delete('expenses', where: 'id = ?', whereArgs: [id]);
      await _touchTrip(txn, tripId);
    });
  }

  /// 每本旅行账的"我的份额"合计（首页总览用）。
  @override
  Future<Map<int, int>> myShareTotalsByTrip() async {
    final rows = await _db.rawQuery(
      'SELECT trip_id, SUM(my_share_minor) AS total '
      'FROM expenses GROUP BY trip_id',
    );
    return {
      for (final r in rows) r['trip_id'] as int: (r['total'] as int?) ?? 0,
    };
  }

  @override
  Future<int> countByTrip(int tripId) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM expenses WHERE trip_id = ?',
      [tripId],
    );
    return rows.first['c'] as int;
  }

  Future<void> _insertSplits(
    Transaction txn,
    int expenseId,
    List<ExpenseSplit> splits,
  ) async {
    for (final s in splits) {
      await txn.insert('splits', {
        'expense_id': expenseId,
        'member_name': s.memberName,
        'share_minor': s.shareMinor,
        'is_me': s.isMe ? 1 : 0,
      });
    }
  }

  /// 刷新旅行的最后修改时间（首页按年月分组用）。
  Future<void> _touchTrip(Transaction txn, int tripId) async {
    await txn.update(
      'trips',
      {'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [tripId],
    );
  }

  Map<String, Object?> _toRow(Expense e) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return {
      'trip_id': e.tripId,
      'category_id': e.categoryId,
      'amount_minor': e.amountMinor,
      'currency': e.currency,
      'exchange_rate': e.exchangeRate,
      'total_base_minor': e.totalBaseMinor,
      'my_share_minor': e.myShareMinor,
      'split_mode': e.splitMode.name,
      'occurred_at': e.occurredAtUtc.millisecondsSinceEpoch,
      'note': e.note,
      'tz_offset_minutes': e.tzOffsetMinutes,
      'created_at': now,
      'updated_at': now,
    };
  }

  Expense _fromRow(Map<String, Object?> r) => Expense(
        id: r['id'] as int,
        tripId: r['trip_id'] as int,
        categoryId: r['category_id'] as int,
        amountMinor: r['amount_minor'] as int,
        currency: r['currency'] as String,
        exchangeRate: (r['exchange_rate'] as num).toDouble(),
        totalBaseMinor: r['total_base_minor'] as int,
        myShareMinor: r['my_share_minor'] as int,
        splitMode: SplitMode.values.byName(r['split_mode'] as String),
        occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
          r['occurred_at'] as int,
          isUtc: true,
        ),
        note: r['note'] as String?,
        tzOffsetMinutes: r['tz_offset_minutes'] as int,
      );
}
