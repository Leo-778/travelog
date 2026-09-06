import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelog/app/app.dart';
import 'package:travelog/app/providers.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/data/repositories/memory_repositories.dart';

void main() {
  Future<(MemoryStore, ProviderContainer, GlobalKey)> launch(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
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
    final capture = GlobalKey();
    await tester.pumpWidget(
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
        child: RepaintBoundary(
          key: capture,
          child: TravelogApp(router: createAppRouter()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      store,
      ProviderScope.containerOf(tester.element(find.byType(TravelogApp))),
      capture,
    );
  }

  Future<void> amount(WidgetTester tester, String digits) async {
    for (final digit in digits.split('')) {
      await tester.tap(find.byKey(ValueKey('expense-key-$digit')));
      await tester.pump();
    }
  }

  testWidgets(
    'startup restores active trip; historical supplement cannot retarget it',
    (tester) async {
      final (store, container, _) = await launch(tester);
      expect(find.text('关西，慢慢走'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('蓝色海岸'), 300);
      await tester.tap(find.text('蓝色海岸'));
      await tester.pumpAndSettle();
      expect(find.text('已结束'), findsOneWidget);
      expect(find.text('我的花费 · USD'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-expense')));
      await tester.pumpAndSettle();
      expect(find.text('蓝色海岸'), findsOneWidget);
      await amount(tester, '100');
      await tester.ensureVisible(find.byKey(const ValueKey('cat-餐饮')));
      await tester.tap(find.byKey(const ValueKey('cat-餐饮')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save-button')));
      await tester.pumpAndSettle();
      expect(store.expenses.last.tripId, 2);
      expect(store.expenses.last.totalBaseMinor, 10000);
      expect(container.read(activeTripIdProvider), 1);
      expect(store.trips.singleWhere((t) => t.id == 2).isArchived, isTrue);
      expect(find.text('我的花费 · USD'), findsOneWidget);
    },
  );

  testWidgets('split edit preserves shares, original time zone and undo', (
    tester,
  ) async {
    final (store, _, _) = await launch(tester);
    await tester.tap(find.byKey(const ValueKey('chapter-花费分析')));
    await tester.pumpAndSettle();
    final lodging = store.categories.singleWhere((c) => c.name == '住宿').id;
    await tester.ensureVisible(
      find.byKey(ValueKey('analysis-category-$lodging')),
    );
    await tester.tap(find.byKey(ValueKey('analysis-category-$lodging')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('鸭川边的小住'));
    await tester.pumpAndSettle();
    expect(find.text('AA 分摊 · 2 人均摊'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('住宿 · 1 笔'), findsOneWidget);
    await tester.tap(find.text('鸭川边的小住'));
    await tester.pumpAndSettle();
    final original = store.expenses.first;
    await tester.ensureVisible(find.byKey(const ValueKey('note-button')));
    await tester.tap(find.byKey(const ValueKey('note-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '鸭川边的小住 · 三晚');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    final edited = store.expenses.first;
    expect(edited.myShareMinor, original.myShareMinor);
    expect(edited.occurredAtUtc, original.occurredAtUtc);
    expect(edited.tzOffsetMinutes, 540);
    expect(edited.splitMode, SplitMode.equal);
    expect(store.splits.single.shareMinor, 84000);
    expect(find.text('住宿 · 1 笔'), findsOneWidget);
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(store.expenses.first.note, original.note);
    expect(store.splits.single.shareMinor, 84000);
  });

  testWidgets(
    'save from analysis keeps view and scroll; changed draft asks once',
    (tester) async {
      final (store, _, _) = await launch(tester);
      await tester.tap(find.byKey(const ValueKey('chapter-花费分析')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -420));
      await tester.pumpAndSettle();
      final before = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .pixels;
      await tester.tap(find.byKey(const ValueKey('add-expense')));
      await tester.pumpAndSettle();
      await amount(tester, '64');
      await tester.tap(find.bySemanticsLabel('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('放弃这次修改？'), findsOneWidget);
      await tester.tap(find.text('继续填写'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('cat-餐饮')));
      await tester.tap(find.byKey(const ValueKey('cat-餐饮')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save-button')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('花费分析，当前章节'), findsOneWidget);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .pixels,
        closeTo(before, 1),
      );
      expect(store.expenses.last.amountMinor, 6400);
    },
  );

  testWidgets(
    'phone layouts render records, collection and narrow dark entry',
    (tester) async {
      if (const bool.fromEnvironment('CAPTURE_REDESIGN')) {
        final data = await rootBundle.load(
          'assets/fonts/NotoSansSC-Variable.ttf',
        );
        for (final family in ['Travelog Sans', 'Roboto', 'Ahem']) {
          await (FontLoader(family)..addFont(Future.value(data))).load();
        }
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      }
      final (_, container, boundary) = await launch(tester);
      Future<void> capture(String name) async {
        expect(tester.takeException(), isNull);
        if (!const bool.fromEnvironment('CAPTURE_REDESIGN')) return;
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final output = File('.impeccable/review/$name.png');
          await output.parent.create(recursive: true);
          await output.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await capture('flutter-phone-records');
      await tester.tap(find.byKey(const ValueKey('chapter-花费分析')));
      await tester.pumpAndSettle();
      await capture('flutter-phone-analysis');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await capture('flutter-phone-collection');
      await tester.tap(find.text('关西，慢慢走'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-expense')));
      await tester.pumpAndSettle();
      await amount(tester, '1280');
      await capture('flutter-phone-entry');
      tester.view.physicalSize = const Size(320, 740);
      container.read(appearanceProvider.notifier).state = ThemeMode.dark;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await capture('flutter-narrow-dark-entry');
      expect(
        tester.getRect(find.byKey(const ValueKey('save-button'))).bottom,
        lessThanOrEqualTo(740),
      );
    },
  );
}
