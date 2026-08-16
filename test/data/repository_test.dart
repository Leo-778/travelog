import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/data/db/database.dart';
import 'package:travelog/data/repositories/category_repository.dart';
import 'package:travelog/data/repositories/exchange_rate_repository.dart';
import 'package:travelog/data/repositories/expense_repository.dart';
import 'package:travelog/data/repositories/trip_repository.dart';

import '../helpers/test_db.dart';

void main() {
  late Database db;
  late TripRepository trips;
  late ExpenseRepository expenses;
  late CategoryRepository categories;
  late ExchangeRateRepository rates;

  setUpAll(initTestDatabaseFactory);

  setUp(() async {
    db = await openAppDatabase(inMemoryDatabasePath);
    trips = SqlTripRepository(db);
    expenses = SqlExpenseRepository(db);
    categories = SqlCategoryRepository(db);
    rates = SqlExchangeRateRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Trip newTrip({String title = '东京漫游'}) => Trip(
        title: title,
        destination: '东京',
        startDate: DateTime(2025, 12, 20),
        endDate: DateTime(2025, 12, 27),
        baseCurrency: 'CNY',
        memberCount: 2,
      );

  Expense soloExpense(int tripId, int categoryId, int amountMinor) => Expense(
        tripId: tripId,
        categoryId: categoryId,
        amountMinor: amountMinor,
        currency: 'CNY',
        exchangeRate: 1,
        totalBaseMinor: amountMinor,
        myShareMinor: amountMinor,
        splitMode: SplitMode.solo,
        occurredAtUtc: DateTime.utc(2025, 12, 20, 10),
        tzOffsetMinutes: 480,
      );

  group('TripRepository', () {
    test('create, get, update, archive, delete', () async {
      final id = await trips.create(newTrip());
      expect(id, greaterThan(0));

      final loaded = await trips.getById(id);
      expect(loaded!.title, '东京漫游');
      expect(loaded.startDate, DateTime(2025, 12, 20));

      await trips.update(loaded.copyWith(title: '关西深度游'));
      expect((await trips.getById(id))!.title, '关西深度游');

      await trips.setArchived(id, true);
      expect((await trips.getById(id))!.isArchived, isTrue);
      expect(await trips.getAll(includeArchived: false), isEmpty);
      expect((await trips.getAll()).length, 1);

      await trips.delete(id);
      expect(await trips.getById(id), isNull);
    });

    test('destination/date can be null (minimal trip)', () async {
      final id = await trips.create(Trip(title: '说走就走'));
      final loaded = await trips.getById(id);
      expect(loaded!.destination, isNull);
      expect(loaded.startDate, isNull);
      expect(loaded.baseCurrency, 'CNY');
      expect(loaded.updatedAt, isNotNull);
    });

    test('getAll orders by last-modified; update/archive refresh it', () async {
      final a = await trips.create(newTrip(title: 'A'));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final b = await trips.create(newTrip(title: 'B'));

      var all = await trips.getAll();
      expect(all.map((t) => t.title).toList(), ['B', 'A']);

      // 改名 A → A 变为最近修改，排到最前
      final loadedA = (await trips.getById(a))!;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await trips.update(loadedA.copyWith(title: 'A2'));
      all = await trips.getAll();
      expect(all.map((t) => t.title).toList(), ['A2', 'B']);

      // 归档 B → B 变为最近修改
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await trips.setArchived(b, true);
      all = await trips.getAll();
      expect(all.map((t) => t.title).toList(), ['B', 'A2']);
    });
  });

  group('ExpenseRepository', () {
    test('add solo expense and query by trip', () async {
      final tripId = await trips.create(newTrip());
      final categoryId = (await categories.getAll()).first.id;

      await expenses.add(soloExpense(tripId, categoryId, 40000), const []);

      final all = await expenses.getByTrip(tripId);
      expect(all.length, 1);
      expect(all.single.myShareMinor, 40000);
      expect(all.single.splitMode, SplitMode.solo);
    });

    test('add equal split with transaction and read splits back', () async {
      final tripId = await trips.create(newTrip());
      final categoryId = (await categories.getAll()).first.id;

      final expense = Expense(
        tripId: tripId,
        categoryId: categoryId,
        amountMinor: 40000,
        currency: 'CNY',
        exchangeRate: 1,
        totalBaseMinor: 40000,
        myShareMinor: 10000,
        splitMode: SplitMode.equal,
        occurredAtUtc: DateTime.utc(2025, 12, 20, 18),
        tzOffsetMinutes: 480,
      );
      final id = await expenses.add(expense, const [
        ExpenseSplit(expenseId: 0, shareMinor: 10000),
        ExpenseSplit(expenseId: 0, memberName: '小李', shareMinor: 10000),
        ExpenseSplit(expenseId: 0, memberName: '小王', shareMinor: 10000),
      ]);

      final splits = await expenses.getSplits(id);
      expect(splits.length, 3);
      expect(splits.every((s) => s.expenseId == id), isTrue);
    });

    test('update replaces splits wholesale', () async {
      final tripId = await trips.create(newTrip());
      final categoryId = (await categories.getAll()).first.id;
      final id = await expenses.add(
        soloExpense(tripId, categoryId, 40000),
        const [],
      );

      final updated = soloExpense(tripId, categoryId, 60000);
      await expenses.update(
        Expense(
          id: id,
          tripId: updated.tripId,
          categoryId: updated.categoryId,
          amountMinor: 60000,
          currency: 'CNY',
          exchangeRate: 1,
          totalBaseMinor: 60000,
          myShareMinor: 30000,
          splitMode: SplitMode.equal,
          occurredAtUtc: DateTime.utc(2025, 12, 20, 18),
          tzOffsetMinutes: 480,
        ),
        const [ExpenseSplit(expenseId: 0, shareMinor: 30000)],
      );

      expect((await expenses.getById(id))!.myShareMinor, 30000);
      expect(await expenses.getSplits(id), hasLength(1));
    });

    test('delete removes expense and its splits (cascade)', () async {
      final tripId = await trips.create(newTrip());
      final categoryId = (await categories.getAll()).first.id;
      final id = await expenses.add(
        soloExpense(tripId, categoryId, 100),
        const [ExpenseSplit(expenseId: 0, shareMinor: 50)],
      );

      await expenses.delete(id);
      expect(await expenses.getById(id), isNull);
      expect(await expenses.getSplits(id), isEmpty);
    });

    test('myShareTotalsByTrip aggregates per trip', () async {
      final t1 = await trips.create(newTrip(title: 'A'));
      final t2 = await trips.create(newTrip(title: 'B'));
      final categoryId = (await categories.getAll()).first.id;

      await expenses.add(soloExpense(t1, categoryId, 10000), const []);
      await expenses.add(soloExpense(t1, categoryId, 20000), const []);
      await expenses.add(soloExpense(t2, categoryId, 500), const []);

      final totals = await expenses.myShareTotalsByTrip();
      expect(totals[t1], 30000);
      expect(totals[t2], 500);
    });

    test('expense add/delete refreshes trip updated_at', () async {
      final tripId = await trips.create(newTrip());
      final categoryId = (await categories.getAll()).first.id;
      final before = (await trips.getById(tripId))!.updatedAt!;

      await Future<void>.delayed(const Duration(milliseconds: 5));
      final id =
          await expenses.add(soloExpense(tripId, categoryId, 100), const []);
      final afterAdd = (await trips.getById(tripId))!.updatedAt!;
      expect(afterAdd.isAfter(before), isTrue, reason: '记账刷新修改时间');

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await expenses.delete(id);
      final afterDelete = (await trips.getById(tripId))!.updatedAt!;
      expect(afterDelete.isAfter(afterAdd), isTrue, reason: '删账刷新修改时间');
    });
  });

  group('CategoryRepository', () {
    test('seeded preset categories: 8 top + 23 children', () async {
      final all = await categories.getAll();
      expect(all.where((c) => c.parentId == null).length, 8);
      expect(all.where((c) => c.parentId != null).length, 23);
      expect(all.every((c) => c.isSystem), isTrue);
    });

    test('add custom top-level and child categories', () async {
      final topId = await categories.addTop('红包', '🧧');
      final childId = await categories.addChild(topId, '份子钱');

      final all = await categories.getAll();
      final top = all.firstWhere((c) => c.id == topId);
      expect(top.isSystem, isFalse);
      final child = all.firstWhere((c) => c.id == childId);
      expect(child.parentId, topId);
    });

    test('update modifies icon/color/name/hidden, keeps others', () async {
      final food = (await categories.getAll())
          .firstWhere((c) => c.name == '餐饮' && c.parentId == null);

      // 系统预设也允许改图标与颜色（仅删除受限）
      await categories.update(food.id, icon: '🍜', color: '#FF0000');
      var reloaded = (await categories.getAll(includeHidden: true))
          .firstWhere((c) => c.id == food.id);
      expect(reloaded.icon, '🍜');
      expect(reloaded.color, '#FF0000');
      expect(reloaded.name, '餐饮');

      // 隐藏 + 改名（自定义分类）
      final topId = await categories.addTop('红包', '🧧', color: '#10B981');
      await categories.update(topId,
          name: '随礼', icon: '🧨', color: '#8B5CF6', isHidden: true);
      reloaded = (await categories.getAll(includeHidden: true))
          .firstWhere((c) => c.id == topId);
      expect(reloaded.name, '随礼');
      expect(reloaded.icon, '🧨');
      expect(reloaded.color, '#8B5CF6');
      expect(reloaded.isHidden, isTrue);
      expect(reloaded.isSystem, isFalse);
    });

    test('system categories can be hidden (but not deleted)', () async {
      final food = (await categories.getAll())
          .firstWhere((c) => c.name == '餐饮' && c.parentId == null);
      await categories.setHidden(food.id, true);
      var reloaded = (await categories.getAll(includeHidden: true))
          .firstWhere((c) => c.id == food.id);
      expect(reloaded.isHidden, isTrue);

      await categories.setHidden(food.id, false);
      expect(await categories.deleteCustom(food.id), isFalse,
          reason: 'system category cannot be deleted');
    });

    test('deleteCustom removes unused custom category, refuses used one',
        () async {
      final tripId = await trips.create(newTrip());
      final topId = await categories.addTop('红包', '🧧');
      final childId = await categories.addChild(topId, '份子钱');

      // 无引用：删除成功，子分类级联删除
      expect(await categories.deleteCustom(topId), isTrue);
      var all = await categories.getAll();
      expect(all.any((c) => c.id == topId), isFalse);
      expect(all.any((c) => c.id == childId), isFalse);

      // 被账目引用：拒绝删除
      final topId2 = await categories.addTop('行程险', '🛡️');
      await expenses.add(soloExpense(tripId, topId2, 10000), const []);
      expect(await categories.deleteCustom(topId2), isFalse);
      all = await categories.getAll();
      expect(all.any((c) => c.id == topId2), isTrue);
    });
  });

  group('ExchangeRateRepository', () {
    test('upsert creates then updates; delete removes', () async {
      final tripId = await trips.create(newTrip());

      await rates.upsert(tripId, 'JPY', 0.05);
      expect(await rates.getRate(tripId, 'JPY'), 0.05);

      await rates.upsert(tripId, 'JPY', 0.048);
      final list = await rates.getByTrip(tripId);
      expect(list.length, 1, reason: 'upsert must not duplicate');
      expect(list.single.rate, 0.048);

      await rates.delete(list.single.id);
      expect(await rates.getRate(tripId, 'JPY'), isNull);
    });
  });
}
