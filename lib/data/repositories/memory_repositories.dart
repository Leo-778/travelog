/// 内存仓储实现（Web 原型用）：与 SQLite 实现同一接口，数据仅存内存。
///
/// 原型目的：浏览器里快速评审 UI/交互。刷新页面数据重置。
library;

import '../../core/icons.dart';
import '../../core/models.dart';
import '../db/preset_categories.dart';
import 'category_repository.dart';
import 'exchange_rate_repository.dart';
import 'expense_repository.dart';
import 'trip_repository.dart';

/// 共享内存存储（四个仓储共用同一份数据）。
class MemoryStore {
  final trips = <Trip>[];
  final categories = <Category>[];
  final expenses = <Expense>[];
  final splits = <ExpenseSplit>[];
  final rates = <ExchangeRate>[];

  int _tripSeq = 0;
  int _categorySeq = 0;
  int _expenseSeq = 0;
  int _splitSeq = 0;
  int _rateSeq = 0;

  int nextTripId() => ++_tripSeq;
  int nextCategoryId() => ++_categorySeq;
  int nextExpenseId() => ++_expenseSeq;
  int nextSplitId() => ++_splitSeq;
  int nextRateId() => ++_rateSeq;

  /// 刷新旅行的最后修改时间（首页按年月分组用）。
  void touchTrip(int tripId) {
    final i = trips.indexWhere((t) => t.id == tripId);
    if (i >= 0) {
      trips[i] = trips[i].copyWith(updatedAt: DateTime.now().toUtc());
    }
  }

  /// 写入系统预设分类（与 SQLite 种子一致）。
  void seedPresetCategories() {
    var order = 0;
    for (final spec in presetCategories) {
      final parentId = nextCategoryId();
      categories.add(
        Category(
          id: parentId,
          name: spec.name,
          icon: spec.icon,
          color: spec.color,
          isSystem: true,
          orderIndex: order++,
        ),
      );
      for (var i = 0; i < spec.children.length; i++) {
        categories.add(
          Category(
            id: nextCategoryId(),
            parentId: parentId,
            name: spec.children[i],
            icon: presetSubIcon(spec.children[i]),
            color: spec.color,
            isSystem: true,
            orderIndex: i,
          ),
        );
      }
    }
  }
}

class MemoryTripRepository implements TripRepository {
  MemoryTripRepository(this.store);

  final MemoryStore store;

  @override
  Future<List<Trip>> getAll({bool includeArchived = true}) async {
    final list =
        store.trips.where((t) => includeArchived || !t.isArchived).toList()
          ..sort((a, b) {
            // 最近修改的在前（与 SQL updated_at DESC, id DESC 一致）
            final byTime =
                (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                    .compareTo(
                      a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                    );
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          });
    return list;
  }

  @override
  Future<Trip?> getById(int id) async {
    for (final t in store.trips) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<int> create(Trip trip) async {
    final id = store.nextTripId();
    store.trips.add(
      Trip(
        id: id,
        title: trip.title,
        destination: trip.destination,
        startDate: trip.startDate,
        endDate: trip.endDate,
        baseCurrency: trip.baseCurrency,
        entryCurrency: trip.entryCurrency,
        memberCount: trip.memberCount,
        isArchived: trip.isArchived,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    return id;
  }

  @override
  Future<void> update(Trip trip) async {
    final i = store.trips.indexWhere((t) => t.id == trip.id);
    if (i >= 0) {
      store.trips[i] = trip.copyWith(updatedAt: DateTime.now().toUtc());
    }
  }

  @override
  Future<void> setArchived(int id, bool value) async {
    final i = store.trips.indexWhere((t) => t.id == id);
    if (i >= 0) {
      store.trips[i] = store.trips[i].copyWith(
        isArchived: value,
        updatedAt: DateTime.now().toUtc(),
      );
    }
  }

  @override
  Future<void> delete(int id) async {
    store.trips.removeWhere((t) => t.id == id);
    final expenseIds = store.expenses
        .where((e) => e.tripId == id)
        .map((e) => e.id)
        .toSet();
    store.expenses.removeWhere((e) => e.tripId == id);
    store.splits.removeWhere((s) => expenseIds.contains(s.expenseId));
    store.rates.removeWhere((r) => r.tripId == id);
  }
}

class MemoryExpenseRepository implements ExpenseRepository {
  MemoryExpenseRepository(this.store);

  final MemoryStore store;

  @override
  Future<List<Expense>> getByTrip(int tripId) async {
    final list = store.expenses.where((e) => e.tripId == tripId).toList()
      ..sort((a, b) => a.occurredAtUtc.compareTo(b.occurredAtUtc));
    return list;
  }

  @override
  Future<Expense?> getById(int id) async {
    for (final e in store.expenses) {
      if (e.id == id) return e;
    }
    return null;
  }

  @override
  Future<List<ExpenseSplit>> getSplits(int expenseId) async {
    return store.splits.where((s) => s.expenseId == expenseId).toList();
  }

  @override
  Future<int> add(Expense expense, List<ExpenseSplit> splits) async {
    final id = store.nextExpenseId();
    store.expenses.add(_withId(expense, id));
    for (final s in splits) {
      store.splits.add(
        ExpenseSplit(
          id: store.nextSplitId(),
          expenseId: id,
          memberName: s.memberName,
          shareMinor: s.shareMinor,
          isMe: s.isMe,
        ),
      );
    }
    store.touchTrip(expense.tripId);
    return id;
  }

  @override
  Future<void> update(Expense expense, List<ExpenseSplit> splits) async {
    final i = store.expenses.indexWhere((e) => e.id == expense.id);
    if (i >= 0) store.expenses[i] = expense;
    store.splits.removeWhere((s) => s.expenseId == expense.id);
    for (final s in splits) {
      store.splits.add(
        ExpenseSplit(
          id: store.nextSplitId(),
          expenseId: expense.id,
          memberName: s.memberName,
          shareMinor: s.shareMinor,
          isMe: s.isMe,
        ),
      );
    }
    store.touchTrip(expense.tripId);
  }

  @override
  Future<void> delete(int id) async {
    final target = store.expenses.where((e) => e.id == id).firstOrNull;
    if (target != null) store.touchTrip(target.tripId);
    store.expenses.removeWhere((e) => e.id == id);
    store.splits.removeWhere((s) => s.expenseId == id);
  }

  @override
  Future<Map<int, int>> myShareTotalsByTrip() async {
    final map = <int, int>{};
    for (final e in store.expenses) {
      map[e.tripId] = (map[e.tripId] ?? 0) + e.myShareMinor;
    }
    return map;
  }

  @override
  Future<int> countByTrip(int tripId) async {
    return store.expenses.where((e) => e.tripId == tripId).length;
  }

  Expense _withId(Expense e, int id) => Expense(
    id: id,
    tripId: e.tripId,
    categoryId: e.categoryId,
    amountMinor: e.amountMinor,
    currency: e.currency,
    exchangeRate: e.exchangeRate,
    totalBaseMinor: e.totalBaseMinor,
    myShareMinor: e.myShareMinor,
    splitMode: e.splitMode,
    occurredAtUtc: e.occurredAtUtc,
    note: e.note,
    tzOffsetMinutes: e.tzOffsetMinutes,
  );
}

class MemoryCategoryRepository implements CategoryRepository {
  MemoryCategoryRepository(this.store);

  final MemoryStore store;

  @override
  Future<List<Category>> getAll({bool includeHidden = false}) async {
    final list =
        store.categories.where((c) => includeHidden || !c.isHidden).toList()
          ..sort((a, b) {
            final byOrder = a.orderIndex.compareTo(b.orderIndex);
            return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
          });
    return list;
  }

  @override
  Future<Map<int, Category>> getAllAsMap({bool includeHidden = false}) async {
    final all = await getAll(includeHidden: includeHidden);
    return {for (final c in all) c.id: c};
  }

  @override
  Future<int> addTop(
    String name,
    String icon, {
    String color = '#64748B',
  }) async {
    final maxOrder = store.categories
        .where((c) => c.parentId == null)
        .fold<int>(0, (m, c) => c.orderIndex > m ? c.orderIndex : m);
    final id = store.nextCategoryId();
    store.categories.add(
      Category(
        id: id,
        name: name,
        icon: icon,
        color: color,
        orderIndex: maxOrder + 1,
      ),
    );
    return id;
  }

  @override
  Future<int> addChild(
    int parentId,
    String name, {
    String icon = '',
    String color = '',
  }) async {
    final id = store.nextCategoryId();
    store.categories.add(
      Category(
        id: id,
        parentId: parentId,
        name: name,
        icon: icon,
        color: color,
      ),
    );
    return id;
  }

  @override
  Future<void> update(
    int id, {
    String? name,
    String? icon,
    String? color,
    bool? isHidden,
  }) async {
    final i = store.categories.indexWhere((c) => c.id == id);
    if (i < 0) return;
    final c = store.categories[i];
    store.categories[i] = Category(
      id: c.id,
      parentId: c.parentId,
      name: name ?? c.name,
      icon: icon ?? c.icon,
      color: color ?? c.color,
      isSystem: c.isSystem,
      isHidden: isHidden ?? c.isHidden,
      orderIndex: c.orderIndex,
    );
  }

  @override
  Future<void> setHidden(int id, bool hidden) async {
    final i = store.categories.indexWhere((c) => c.id == id);
    if (i >= 0) {
      final c = store.categories[i];
      store.categories[i] = Category(
        id: c.id,
        parentId: c.parentId,
        name: c.name,
        icon: c.icon,
        color: c.color,
        isSystem: c.isSystem,
        isHidden: hidden,
        orderIndex: c.orderIndex,
      );
    }
  }

  @override
  Future<bool> deleteCustom(int id) async {
    final target = store.categories.where((c) => c.id == id).firstOrNull;
    if (target == null || target.isSystem) return false;
    final ids = <int>{id};
    ids.addAll(
      store.categories.where((c) => c.parentId == id).map((c) => c.id),
    );
    if (store.expenses.any((e) => ids.contains(e.categoryId))) return false;
    store.categories.removeWhere((c) => ids.contains(c.id));
    return true;
  }
}

class MemoryExchangeRateRepository implements ExchangeRateRepository {
  MemoryExchangeRateRepository(this.store);

  final MemoryStore store;

  @override
  Future<List<ExchangeRate>> getByTrip(int tripId) async {
    return store.rates.where((r) => r.tripId == tripId).toList();
  }

  @override
  Future<double?> getRate(int tripId, String currency) async {
    for (final r in store.rates) {
      if (r.tripId == tripId && r.currency == currency) return r.rate;
    }
    return null;
  }

  @override
  Future<void> upsert(int tripId, String currency, double rate) async {
    final i = store.rates.indexWhere(
      (r) => r.tripId == tripId && r.currency == currency,
    );
    if (i >= 0) {
      store.rates[i] = ExchangeRate(
        id: store.rates[i].id,
        tripId: tripId,
        currency: currency,
        rate: rate,
      );
    } else {
      store.rates.add(
        ExchangeRate(
          id: store.nextRateId(),
          tripId: tripId,
          currency: currency,
          rate: rate,
        ),
      );
    }
  }

  @override
  Future<void> delete(int id) async {
    store.rates.removeWhere((r) => r.id == id);
  }
}
