/// Trip 仓储接口：旅行账本的 CRUD 与归档。
library;

import 'package:sqflite/sqflite.dart';

import '../../core/models.dart';

abstract class TripRepository {
  Future<List<Trip>> getAll({bool includeArchived = true});
  Future<Trip?> getById(int id);
  Future<int> create(Trip trip);
  Future<void> update(Trip trip);
  Future<void> setArchived(int id, bool value);

  /// 删除旅行；其账目与分摊级联删除。
  Future<void> delete(int id);
}

/// SQLite 实现（原生 App）。
class SqlTripRepository implements TripRepository {
  SqlTripRepository(this._db);

  final Database _db;

  @override
  Future<List<Trip>> getAll({bool includeArchived = true}) async {
    final rows = await _db.query(
      'trips',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Trip?> getById(int id) async {
    final rows = await _db.query('trips', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  @override
  Future<int> create(Trip trip) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _db.insert('trips', {
      'title': trip.title,
      'destination': trip.destination,
      'start_date': _formatDate(trip.startDate),
      'end_date': _formatDate(trip.endDate),
      'base_currency': trip.baseCurrency,
      'entry_currency': trip.defaultEntryCurrency,
      'member_count': trip.memberCount,
      'is_archived': trip.isArchived ? 1 : 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  @override
  Future<void> update(Trip trip) async {
    await _db.update(
      'trips',
      {
        'title': trip.title,
        'destination': trip.destination,
        'start_date': _formatDate(trip.startDate),
        'end_date': _formatDate(trip.endDate),
        'base_currency': trip.baseCurrency,
        'entry_currency': trip.defaultEntryCurrency,
        'member_count': trip.memberCount,
        'is_archived': trip.isArchived ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [trip.id],
    );
  }

  @override
  Future<void> setArchived(int id, bool value) async {
    await _db.update(
      'trips',
      {
        'is_archived': value ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> delete(int id) async {
    await _db.delete('trips', where: 'id = ?', whereArgs: [id]);
  }

  Trip _fromRow(Map<String, Object?> r) => Trip(
    id: r['id'] as int,
    title: r['title'] as String,
    destination: r['destination'] as String?,
    startDate: _parseDate(r['start_date']),
    endDate: _parseDate(r['end_date']),
    baseCurrency: r['base_currency'] as String,
    entryCurrency: r['entry_currency'] as String?,
    memberCount: r['member_count'] as int,
    isArchived: (r['is_archived'] as int) == 1,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      (r['updated_at'] as int?) ?? (r['created_at'] as int),
      isUtc: true,
    ),
  );

  static String? _formatDate(DateTime? d) {
    if (d == null) return null;
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static DateTime? _parseDate(Object? v) =>
      v == null ? null : DateTime.parse(v as String);
}
