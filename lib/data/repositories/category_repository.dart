/// Category 仓储：分类查询与自定义分类管理。
library;

import 'package:sqflite/sqflite.dart';

import '../../core/models.dart';

abstract class CategoryRepository {
  Future<List<Category>> getAll({bool includeHidden = false});
  Future<Map<int, Category>> getAllAsMap({bool includeHidden = false});
  Future<int> addTop(String name, String icon, {String color = '#64748B'});
  Future<int> addChild(int parentId, String name,
      {String icon = '', String color = ''});
  Future<void> setHidden(int id, bool hidden);

  /// 修改分类的展示属性（图标/颜色/名称/隐藏），未提供的字段保持不变。
  /// 系统预设分类同样允许修改（仅删除受限）。
  Future<void> update(
    int id, {
    String? name,
    String? icon,
    String? color,
    bool? isHidden,
  });

  Future<bool> deleteCustom(int id);
}

/// SQLite 实现（原生 App）。
class SqlCategoryRepository implements CategoryRepository {
  SqlCategoryRepository(this._db);

  final Database _db;

  @override
  Future<List<Category>> getAll({bool includeHidden = false}) async {
    final rows = await _db.query(
      'categories',
      where: includeHidden ? null : 'is_hidden = 0',
      orderBy: 'order_index ASC, id ASC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Map<int, Category>> getAllAsMap({bool includeHidden = false}) async {
    final all = await getAll(includeHidden: includeHidden);
    return {for (final c in all) c.id: c};
  }

  @override
  Future<int> addTop(String name, String icon,
      {String color = '#64748B'}) async {
    final maxOrder = await _maxOrder();
    return _db.insert('categories', {
      'parent_id': null,
      'name': name,
      'icon': icon,
      'color': color,
      'is_system': 0,
      'is_hidden': 0,
      'order_index': maxOrder + 1,
    });
  }

  @override
  Future<int> addChild(int parentId, String name,
      {String icon = '', String color = ''}) async {
    return _db.insert('categories', {
      'parent_id': parentId,
      'name': name,
      'icon': icon,
      'color': color,
      'is_system': 0,
      'is_hidden': 0,
      'order_index': 0,
    });
  }

  @override
  Future<void> update(
    int id, {
    String? name,
    String? icon,
    String? color,
    bool? isHidden,
  }) async {
    final values = <String, Object?>{};
    if (name != null) values['name'] = name;
    if (icon != null) values['icon'] = icon;
    if (color != null) values['color'] = color;
    if (isHidden != null) values['is_hidden'] = isHidden ? 1 : 0;
    if (values.isEmpty) return;
    await _db.update('categories', values, where: 'id = ?', whereArgs: [id]);
  }

  /// 隐藏/显示分类（系统预设可隐藏、不可删除）。
  @override
  Future<void> setHidden(int id, bool hidden) async {
    await _db.update(
      'categories',
      {'is_hidden': hidden ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 删除自定义分类（系统预设拒绝删除）。
  /// 若该分类或其子分类已被账目引用，返回 false 且不删除。
  @override
  Future<bool> deleteCustom(int id) async {
    final children = await _db.query(
      'categories',
      columns: ['id'],
      where: 'parent_id = ?',
      whereArgs: [id],
    );
    final ids = [id, ...children.map((r) => r['id'] as int)];
    final placeholders = List.filled(ids.length, '?').join(',');
    final used = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM expenses '
      'WHERE category_id IN ($placeholders)',
      ids,
    );
    if ((used.first['c'] as int) > 0) return false;
    final deleted = await _db.delete(
      'categories',
      where: 'id = ? AND is_system = 0',
      whereArgs: [id],
    );
    return deleted > 0;
  }

  Future<int> _maxOrder() async {
    final rows = await _db.rawQuery(
      'SELECT MAX(order_index) AS m FROM categories WHERE parent_id IS NULL',
    );
    return (rows.first['m'] as int?) ?? 0;
  }

  Category _fromRow(Map<String, Object?> r) => Category(
        id: r['id'] as int,
        parentId: r['parent_id'] as int?,
        name: r['name'] as String,
        icon: r['icon'] as String,
        color: r['color'] as String,
        isSystem: (r['is_system'] as int) == 1,
        isHidden: (r['is_hidden'] as int) == 1,
        orderIndex: r['order_index'] as int,
      );
}
