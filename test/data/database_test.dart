import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/data/db/database.dart';

import '../helpers/test_db.dart';

void main() {
  setUpAll(initTestDatabaseFactory);

  test('creates schema v1 and seeds preset categories', () async {
    final db = await openAppDatabase(inMemoryDatabasePath);

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first['user_version'], dbSchemaVersion);

    final top = await db.query('categories', where: 'parent_id IS NULL');
    expect(top.length, 8, reason: '8 preset top-level categories');

    final children =
        await db.query('categories', where: 'parent_id IS NOT NULL');
    expect(children.length, 23, reason: '23 preset subcategories');

    final names = top.map((r) => r['name']).toList();
    expect(
      names,
      ['大交通', '住宿', '材料', '餐饮', '小交通', '景点与活动', '纪念品', '其他'],
    );

    // 二级分类带预设图标（v2 起）
    final flight =
        await db.query('categories', where: "name = '机票'");
    expect(flight.single['icon'], '✈️');
    final coffee =
        await db.query('categories', where: "name = '咖啡饮品'");
    expect(coffee.single['icon'], '☕');

    await db.close();
  });

  test('deleting a trip cascades to its expenses', () async {
    final db = await openAppDatabase(inMemoryDatabasePath);
    final now = DateTime.now().millisecondsSinceEpoch;

    final tripId = await db.insert('trips', {
      'title': '东京漫游',
      'base_currency': 'CNY',
      'member_count': 1,
      'is_archived': 0,
      'created_at': now,
      'updated_at': now,
    });
    final categoryId = (await db
            .query('categories', where: 'name = ?', whereArgs: ['餐饮']))
        .first['id'] as int;

    await db.insert('expenses', {
      'trip_id': tripId,
      'category_id': categoryId,
      'amount_minor': 40000,
      'currency': 'CNY',
      'exchange_rate': 1,
      'total_base_minor': 40000,
      'my_share_minor': 10000,
      'split_mode': 'equal',
      'occurred_at': now,
      'tz_offset_minutes': 480,
      'created_at': now,
      'updated_at': now,
    });

    expect((await db.query('expenses')).length, 1);

    await db.delete('trips', where: 'id = ?', whereArgs: [tripId]);
    expect(await db.query('expenses'), isEmpty, reason: 'cascade delete');

    await db.close();
  });

  test('v3 migration backfills trip updated_at from latest expense', () async {
    final db = await openAppDatabase(inMemoryDatabasePath);
    final t0 = 1000;
    final tExpense = 5000;

    final tripId = await db.insert('trips', {
      'title': '老数据',
      'base_currency': 'CNY',
      'member_count': 1,
      'is_archived': 0,
      'created_at': t0,
      'updated_at': t0,
    });
    final categoryId = (await db
            .query('categories', where: 'name = ?', whereArgs: ['餐饮']))
        .first['id'] as int;

    await db.insert('expenses', {
      'trip_id': tripId,
      'category_id': categoryId,
      'amount_minor': 40000,
      'currency': 'CNY',
      'exchange_rate': 1,
      'total_base_minor': 40000,
      'my_share_minor': 40000,
      'split_mode': 'solo',
      'occurred_at': tExpense,
      'tz_offset_minutes': 480,
      'created_at': tExpense,
      'updated_at': tExpense,
    });

    // 模拟老数据：updated_at 落后于最近记账时间
    await db.update(
      'trips',
      {'updated_at': t0},
      where: 'id = ?',
      whereArgs: [tripId],
    );

    await upgradeTripUpdatedAt(db);

    final row = (await db
            .query('trips', where: 'id = ?', whereArgs: [tripId]))
        .single;
    expect(row['updated_at'], tExpense, reason: '回填为最近记账时间');

    // 更老的 updated_at 不应被回退
    await db.update(
      'trips',
      {'updated_at': tExpense + 10},
      where: 'id = ?',
      whereArgs: [tripId],
    );
    await upgradeTripUpdatedAt(db);
    final row2 = (await db
            .query('trips', where: 'id = ?', whereArgs: [tripId]))
        .single;
    expect(row2['updated_at'], tExpense + 10, reason: '不覆盖更新的时间');

    await db.close();
  });
}
