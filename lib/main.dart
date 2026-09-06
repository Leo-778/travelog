import 'dart:ui' show PlatformDispatcher;

import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/currencies.dart';
import 'data/db/database.dart';
import 'data/repositories/category_repository.dart';
import 'data/repositories/exchange_rate_repository.dart';
import 'data/repositories/expense_repository.dart';
import 'data/repositories/memory_repositories.dart';
import 'data/repositories/trip_repository.dart';
import 'prefs_stub.dart' if (dart.library.html) 'prefs_web.dart';
import 'title_stub.dart' if (dart.library.html) 'title_web.dart';

/// 组装仓储实现：原生用 SQLite，Web 用内存（原型）。
List<Override> _repositoryOverrides(Object dbOrStore) {
  if (dbOrStore is MemoryStore) {
    return [
      tripRepositoryProvider.overrideWithValue(MemoryTripRepository(dbOrStore)),
      expenseRepositoryProvider.overrideWithValue(
        MemoryExpenseRepository(dbOrStore),
      ),
      categoryRepositoryProvider.overrideWithValue(
        MemoryCategoryRepository(dbOrStore),
      ),
      exchangeRateRepositoryProvider.overrideWithValue(
        MemoryExchangeRateRepository(dbOrStore),
      ),
    ];
  }
  final db = dbOrStore as Database;
  return [
    tripRepositoryProvider.overrideWithValue(SqlTripRepository(db)),
    expenseRepositoryProvider.overrideWithValue(SqlExpenseRepository(db)),
    categoryRepositoryProvider.overrideWithValue(SqlCategoryRepository(db)),
    exchangeRateRepositoryProvider.overrideWithValue(
      SqlExchangeRateRepository(db),
    ),
  ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web 启动自检标记：标签页标题变成「旅账」即表示 JS 已执行到 main()。
  if (kIsWeb) setDocumentTitle('旅账');

  // 错误自报：任何启动/渲染异常都写进标签页标题，便于远程诊断。
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (kIsWeb) setDocumentTitle('渲染错误: ${details.exception}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kIsWeb) setDocumentTitle('启动错误: $error');
    return true;
  };

  final prefs = await readLastCategoryId();
  final enabledCurrencies = await _readEnabledCurrencies();
  final defaultCurrency = await _readDefaultCurrency();
  final activeTripId = int.tryParse(await readString('active_trip_id') ?? '');
  final appearance = await readString('appearance');
  final Object dbOrStore;
  if (kIsWeb) {
    // Web 原型：内存数据层（刷新重置）
    dbOrStore = MemoryStore()..seedPresetCategories();
  } else {
    dbOrStore = await openAppDatabase(
      p.join(await getDatabasesPath(), dbFileName),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        ..._repositoryOverrides(dbOrStore),
        lastCategoryIdProvider.overrideWith((ref) => prefs),
        enabledCurrenciesProvider.overrideWith((ref) => enabledCurrencies),
        defaultCurrencyProvider.overrideWith((ref) => defaultCurrency),
        activeTripIdProvider.overrideWith((ref) => activeTripId),
        appearanceProvider.overrideWith(
          (ref) => ThemeMode.values.firstWhere(
            (mode) => mode.name == appearance,
            orElse: () => ThemeMode.system,
          ),
        ),
      ],
      child: const TravelogApp(),
    ),
  );
}

Future<List<String>> _readEnabledCurrencies() async {
  final raw = await readString('enabled_currencies');
  if (raw == null) return defaultEnabledCurrencies;
  try {
    final list = (jsonDecode(raw) as List).cast<String>();
    // 人民币始终保留（记账基准兜底）
    return list.contains('CNY') ? list : ['CNY', ...list];
  } catch (_) {
    return defaultEnabledCurrencies;
  }
}

Future<String> _readDefaultCurrency() async {
  final raw = await readString('default_currency');
  if (raw == null || raw.isEmpty) return 'CNY';
  // 只接受全球币种库中存在的代码
  return searchCurrencies('').any((c) => c.code == raw) ? raw : 'CNY';
}
