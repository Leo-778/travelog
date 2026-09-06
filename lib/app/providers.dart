/// Riverpod providers：仓储依赖注入与页面数据的异步加载。
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart' show ThemeMode;

import '../core/currencies.dart';
import '../core/models.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/exchange_rate_repository.dart';
import '../data/repositories/expense_repository.dart';
import '../data/repositories/trip_repository.dart';
import '../data/rate_service.dart';
import '../data/rate_resolver.dart';
import '../prefs_stub.dart' if (dart.library.html) '../prefs_web.dart';

/// 联网汇率服务（记账页选外币时自动查询）。
final rateServiceProvider = Provider<ExchangeRateService>(
  (ref) => ExchangeRateService(),
);

/// 三层缓存汇率解析器（内存 → 数据库 → 联网）。
final rateResolverProvider = Provider<RateResolver>(
  (ref) => RateResolver(
    network: ref.watch(rateServiceProvider),
    repository: ref.watch(exchangeRateRepositoryProvider),
  ),
);

// ---------- 仓储实现（由 main() 注入：原生用 SQLite，Web 用内存） ----------

final tripRepositoryProvider = Provider<TripRepository>(
  (ref) =>
      throw UnimplementedError('tripRepositoryProvider must be overridden'),
);
final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) =>
      throw UnimplementedError('expenseRepositoryProvider must be overridden'),
);
final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) =>
      throw UnimplementedError('categoryRepositoryProvider must be overridden'),
);
final exchangeRateRepositoryProvider = Provider<ExchangeRateRepository>(
  (ref) => throw UnimplementedError(
    'exchangeRateRepositoryProvider must be overridden',
  ),
);

// ---------- 页面数据 ----------

/// 首页旅行列表（含归档）。
final tripsProvider = FutureProvider<List<Trip>>(
  (ref) => ref.watch(tripRepositoryProvider).getAll(),
);

/// 每本旅行账的"我的份额"合计（首页卡片总花费）。
final tripTotalsProvider = FutureProvider<Map<int, int>>(
  (ref) => ref.watch(expenseRepositoryProvider).myShareTotalsByTrip(),
);

final tripProvider = FutureProvider.family<Trip?, int>(
  (ref, id) => ref.watch(tripRepositoryProvider).getById(id),
);

final expensesProvider = FutureProvider.family<List<Expense>, int>(
  (ref, tripId) => ref.watch(expenseRepositoryProvider).getByTrip(tripId),
);

final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(categoryRepositoryProvider).getAll(),
);

final tripRatesProvider = FutureProvider.family<List<ExchangeRate>, int>(
  (ref, tripId) => ref.watch(exchangeRateRepositoryProvider).getByTrip(tripId),
);

/// 上次使用的分类 id（全局记忆，main() 从偏好存储恢复）。
final lastCategoryIdProvider = StateProvider<int?>((ref) => null);

/// 启用的币种列表（设置页可增删；main() 从偏好存储恢复）。
final enabledCurrenciesProvider = StateProvider<List<String>>(
  (ref) => defaultEnabledCurrencies,
);

/// 保存启用的币种列表并持久化。
Future<void> saveEnabledCurrencies(WidgetRef ref, List<String> codes) async {
  ref.read(enabledCurrenciesProvider.notifier).state = List.of(codes);
  await writeString('enabled_currencies', jsonEncode(codes));
}

/// 新建旅行默认使用的基础币种（设置页可改；main() 从偏好存储恢复）。
final defaultCurrencyProvider = StateProvider<String>((ref) => 'CNY');

/// 保存默认币种并持久化。
Future<void> saveDefaultCurrency(WidgetRef ref, String code) async {
  ref.read(defaultCurrencyProvider.notifier).state = code;
  await writeString('default_currency', code);
}

/// 记账时记住最近使用的分类。
Future<void> rememberCategory(WidgetRef ref, int categoryId) async {
  ref.read(lastCategoryIdProvider.notifier).state = categoryId;
  await writeLastCategoryId(categoryId);
}

/// 当前旅行是显式选择的进行中旅行，浏览历史不会改变它。
final activeTripIdProvider = StateProvider<int?>((ref) => null);
Future<void> rememberActiveTrip(WidgetRef ref, int? id) async {
  ref.read(activeTripIdProvider.notifier).state = id;
  await writeString('active_trip_id', id?.toString() ?? '');
}

final appearanceProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
Future<void> saveAppearance(WidgetRef ref, ThemeMode mode) async {
  ref.read(appearanceProvider.notifier).state = mode;
  await writeString('appearance', mode.name);
}
