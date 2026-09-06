// 本地开发预览专用：演示数据不会进入正式 main.dart。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:travelog/app/app.dart';
import 'package:travelog/app/providers.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/data/repositories/memory_repositories.dart';
import 'package:travelog/title_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setDocumentTitle('旅账 · Flutter 预览');
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    setDocumentTitle('预览错误: ${details.exception}');
  };
  final store = MemoryStore()..seedPresetCategories();
  final trips = MemoryTripRepository(store);
  final current = await trips.create(
    const Trip(title: '关西，慢慢走', entryCurrency: 'CNY'),
  );
  final history = await trips.create(
    const Trip(title: '蓝色海岸', baseCurrency: 'USD', isArchived: true),
  );
  final meals = store.categories.singleWhere((c) => c.name == '餐饮').id;
  final lodging = store.categories.singleWhere((c) => c.name == '住宿').id;
  final expenses = MemoryExpenseRepository(store);
  await expenses.add(
    Expense(
      tripId: current,
      categoryId: lodging,
      amountMinor: 168000,
      currency: 'CNY',
      exchangeRate: 1,
      totalBaseMinor: 168000,
      myShareMinor: 84000,
      splitMode: SplitMode.equal,
      occurredAtUtc: DateTime.utc(2026, 9, 3, 7, 40),
      tzOffsetMinutes: 540,
      note: '鸭川边的小住',
    ),
    [const ExpenseSplit(expenseId: 0, shareMinor: 84000)],
  );
  for (var day = 4; day <= 12; day++) {
    await expenses.add(
      Expense(
        tripId: current,
        categoryId: meals,
        amountMinor: 280000,
        currency: 'JPY',
        exchangeRate: .05,
        totalBaseMinor: 14000,
        myShareMinor: 14000,
        splitMode: SplitMode.solo,
        occurredAtUtc: DateTime.utc(2026, 9, day, 3, 30),
        tzOffsetMinutes: 540,
        note: day == 12 ? '锦市场的午饭' : '巷子里的小餐馆',
      ),
      [],
    );
  }
  await expenses.add(
    Expense(
      tripId: history,
      categoryId: meals,
      amountMinor: 2000,
      currency: 'USD',
      exchangeRate: 1,
      totalBaseMinor: 2000,
      myShareMinor: 2000,
      splitMode: SplitMode.solo,
      occurredAtUtc: DateTime.utc(2026, 6, 12),
      note: '海边早餐',
    ),
    [],
  );

  runApp(
    ProviderScope(
      overrides: [
        tripRepositoryProvider.overrideWithValue(trips),
        expenseRepositoryProvider.overrideWithValue(expenses),
        categoryRepositoryProvider.overrideWithValue(
          MemoryCategoryRepository(store),
        ),
        exchangeRateRepositoryProvider.overrideWithValue(
          MemoryExchangeRateRepository(store),
        ),
        activeTripIdProvider.overrideWith((ref) => current),
      ],
      child: const TravelogApp(),
    ),
  );
  RendererBinding.instance.ensureSemantics();
}
