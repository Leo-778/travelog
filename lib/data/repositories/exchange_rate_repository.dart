/// ExchangeRate 仓储：旅行默认汇率表。
library;

import 'package:sqflite/sqflite.dart';

import '../../core/models.dart';

abstract class ExchangeRateRepository {
  Future<List<ExchangeRate>> getByTrip(int tripId);
  Future<double?> getRate(int tripId, String currency);
  Future<void> upsert(int tripId, String currency, double rate);
  Future<void> delete(int id);
}

/// SQLite 实现（原生 App）。
class SqlExchangeRateRepository implements ExchangeRateRepository {
  SqlExchangeRateRepository(this._db);

  final Database _db;

  @override
  Future<List<ExchangeRate>> getByTrip(int tripId) async {
    final rows = await _db.query(
      'exchange_rates',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'currency ASC',
    );
    return rows
        .map((r) => ExchangeRate(
              id: r['id'] as int,
              tripId: r['trip_id'] as int,
              currency: r['currency'] as String,
              rate: (r['rate'] as num).toDouble(),
            ))
        .toList();
  }

  @override
  Future<double?> getRate(int tripId, String currency) async {
    final rows = await _db.query(
      'exchange_rates',
      columns: ['rate'],
      where: 'trip_id = ? AND currency = ?',
      whereArgs: [tripId, currency],
    );
    if (rows.isEmpty) return null;
    return (rows.first['rate'] as num).toDouble();
  }

  /// 存在则更新，否则新增。
  @override
  Future<void> upsert(int tripId, String currency, double rate) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = await _db.update(
      'exchange_rates',
      {'rate': rate, 'updated_at': now},
      where: 'trip_id = ? AND currency = ?',
      whereArgs: [tripId, currency],
    );
    if (updated == 0) {
      await _db.insert('exchange_rates', {
        'trip_id': tripId,
        'currency': currency,
        'rate': rate,
        'updated_at': now,
      });
    }
  }

  @override
  Future<void> delete(int id) async {
    await _db.delete('exchange_rates', where: 'id = ?', whereArgs: [id]);
  }
}
