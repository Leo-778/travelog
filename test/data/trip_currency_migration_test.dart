import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:travelog/data/db/database.dart';
import 'package:travelog/data/repositories/trip_repository.dart';
import '../helpers/test_db.dart';

void main() {
  setUpAll(initTestDatabaseFactory);
  test('v3 database upgrades without revaluing an existing trip', () async {
    final dir = await Directory.systemTemp.createTemp('travelog-migration-');
    final path = '${dir.path}/travelog.db';
    final old = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE trips (id INTEGER PRIMARY KEY, title TEXT, destination TEXT, start_date TEXT, end_date TEXT, base_currency TEXT, member_count INTEGER, is_archived INTEGER, created_at INTEGER, updated_at INTEGER)',
          );
          await db.insert('trips', {
            'id': 1,
            'title': '旧旅行',
            'base_currency': 'USD',
            'member_count': 1,
            'is_archived': 1,
            'created_at': 10,
            'updated_at': 20,
          });
        },
      ),
    );
    await old.close();
    final db = await openAppDatabase(path);
    try {
      final repo = SqlTripRepository(db);
      final trip = (await repo.getById(1))!;
      expect(trip.baseCurrency, 'USD');
      expect(trip.defaultEntryCurrency, 'USD');
      expect(trip.isArchived, isTrue);
      await repo.update(trip.copyWith(entryCurrency: 'JPY'));
      final changed = (await repo.getById(1))!;
      expect(changed.baseCurrency, 'USD');
      expect(changed.defaultEntryCurrency, 'JPY');
    } finally {
      await db.close();
      await databaseFactory.deleteDatabase(path);
      await dir.delete();
    }
  });
}
