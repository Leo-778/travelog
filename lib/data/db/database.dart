/// SQLite 数据库：schema 定义、建库与预设分类种子。
///
/// 本地唯一存储（零后端）。金额字段一律为最小货币单位（分）的整数。
/// 时间字段为 epoch 毫秒（UTC）；旅行当地语义由 tz_offset_minutes 承载。
library;

import 'package:sqflite/sqflite.dart';

import '../../core/icons.dart';
import 'preset_categories.dart';

const dbFileName = 'travelog.db';
const dbSchemaVersion = 4;

/// 连接级配置（每次打开连接时执行；PRAGMA foreign_keys 不能在事务内
/// 修改，因此必须放在 onConfigure 而不是 onCreate）。
Future<void> configureDatabase(Database db) async {
  await db.execute('PRAGMA foreign_keys = ON');
}

/// Schema 初始化（建表 + 种子），供本地与 Web 两种打开方式复用。
Future<void> initSchema(Database db) async {
  for (final stmt in _ddlStatements) {
    await db.execute(stmt);
  }
  await _seedPresetCategories(db);
}

/// v1 → v2：为预设二级分类补齐图标（按名称匹配更新）。
Future<void> upgradeSubcategoryIcons(DatabaseExecutor db) async {
  for (final entry in presetSubcategoryIcons.entries) {
    await db.update(
      'categories',
      {'icon': entry.value},
      where: 'name = ? AND parent_id IS NOT NULL',
      whereArgs: [entry.key],
    );
  }
}

/// v2 → v3：旅行最后修改时间回填。
/// 历史数据里 updated_at 只记了改名/归档时间；把最近一次记账时间并入，
/// 让首页"按年月分组"对老数据也合理。
Future<void> upgradeTripUpdatedAt(DatabaseExecutor db) async {
  final rows = await db.rawQuery(
    'SELECT t.id AS id, t.updated_at AS t_upd, '
    '(SELECT MAX(e.created_at) FROM expenses e WHERE e.trip_id = t.id) AS e_max '
    'FROM trips t',
  );
  for (final r in rows) {
    final tUpd = (r['t_upd'] as int?) ?? 0;
    final eMax = (r['e_max'] as int?) ?? 0;
    if (eMax > tUpd) {
      await db.update(
        'trips',
        {'updated_at': eMax},
        where: 'id = ?',
        whereArgs: [r['id']],
      );
    }
  }
}

/// 打开（或创建）数据库并确保 schema 与种子数据就绪（本地文件路径）。
Future<Database> openAppDatabase(String path) async {
  return openDatabase(
    path,
    version: dbSchemaVersion,
    onConfigure: configureDatabase,
    onCreate: (db, version) => initSchema(db),
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await upgradeSubcategoryIcons(db);
      }
      if (oldVersion < 4) {
        await db.execute('ALTER TABLE trips ADD COLUMN entry_currency TEXT');
      }
      if (oldVersion < 3) {
        await upgradeTripUpdatedAt(db);
      }
    },
  );
}

Future<void> _seedPresetCategories(Database db) async {
  var order = 0;
  for (final spec in presetCategories) {
    final parentId = await db.insert('categories', {
      'parent_id': null,
      'name': spec.name,
      'icon': spec.icon,
      'color': spec.color,
      'is_system': 1,
      'is_hidden': 0,
      'order_index': order++,
    });
    for (var i = 0; i < spec.children.length; i++) {
      await db.insert('categories', {
        'parent_id': parentId,
        'name': spec.children[i],
        'icon': presetSubIcon(spec.children[i]),
        'color': spec.color,
        'is_system': 1,
        'is_hidden': 0,
        'order_index': i,
      });
    }
  }
}

const _ddlStatements = <String>[
  // ===== trips：旅行 = 账本容器 =====
  '''
  CREATE TABLE trips (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT NOT NULL,
    destination TEXT,
    start_date TEXT,
    end_date TEXT,
    base_currency TEXT NOT NULL DEFAULT 'CNY',
    entry_currency TEXT,
    member_count INTEGER NOT NULL DEFAULT 1,
    is_archived INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  'CREATE INDEX idx_trips_updated ON trips(updated_at)',

  // ===== categories：分类（App 级全局，两级）=====
  '''
  CREATE TABLE categories (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    parent_id INTEGER REFERENCES categories(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    icon TEXT NOT NULL DEFAULT '',
    color TEXT NOT NULL DEFAULT '',
    is_system INTEGER NOT NULL DEFAULT 0,
    is_hidden INTEGER NOT NULL DEFAULT 0,
    order_index INTEGER NOT NULL DEFAULT 0
  )
  ''',

  // ===== expenses：账目 =====
  '''
  CREATE TABLE expenses (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(id),
    amount_minor INTEGER NOT NULL,
    currency TEXT NOT NULL DEFAULT 'CNY',
    exchange_rate REAL NOT NULL DEFAULT 1,
    total_base_minor INTEGER NOT NULL,
    my_share_minor INTEGER NOT NULL,
    split_mode TEXT NOT NULL DEFAULT 'solo',
    occurred_at INTEGER NOT NULL,
    note TEXT,
    tz_offset_minutes INTEGER NOT NULL DEFAULT 480,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  'CREATE INDEX idx_expenses_trip_occurred ON expenses(trip_id, occurred_at)',
  'CREATE INDEX idx_expenses_trip_category ON expenses(trip_id, category_id)',

  // ===== splits：分摊明细（split_mode != solo 时存在）=====
  '''
  CREATE TABLE splits (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    expense_id INTEGER NOT NULL REFERENCES expenses(id) ON DELETE CASCADE,
    member_name TEXT,
    share_minor INTEGER NOT NULL,
    is_me INTEGER NOT NULL DEFAULT 0
  )
  ''',
  'CREATE INDEX idx_splits_expense ON splits(expense_id)',

  // ===== exchange_rates：旅行默认汇率表 =====
  '''
  CREATE TABLE exchange_rates (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    currency TEXT NOT NULL,
    rate REAL NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  'CREATE INDEX idx_exchange_rates_trip ON exchange_rates(trip_id)',
];
