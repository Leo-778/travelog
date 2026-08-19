import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelog/app/app.dart';
import 'package:travelog/app/providers.dart';
import 'package:travelog/data/rate_service.dart';
import 'package:travelog/data/repositories/memory_repositories.dart';

void main() {
  Future<MemoryStore> pumpApp(
    WidgetTester tester, {
    Size logicalSize = const Size(390, 844),
  }) async {
    // 真实手机逻辑视口，保护单屏记账的宽高约束。
    tester.view.physicalSize = Size(
      logicalSize.width * 3,
      logicalSize.height * 3,
    );
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: '旅账',
      packageName: 'com.travelog.travelog',
      version: '0.1.4',
      buildNumber: '5',
      buildSignature: '',
      installerStore: null,
    );

    // widget 测试使用内存仓储（同 Web 原型），无需 SQLite/FFI。
    final store = MemoryStore()..seedPresetCategories();
    // 汇率服务用 MockClient：1 CNY = 20 JPY（无真实网络）
    final rateService = ExchangeRateService(
      client: MockClient(
        (request) async => http.Response(
          '{"result":"success","rates":{"JPY":20.0}}',
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tripRepositoryProvider.overrideWithValue(MemoryTripRepository(store)),
          expenseRepositoryProvider.overrideWithValue(
            MemoryExpenseRepository(store),
          ),
          categoryRepositoryProvider.overrideWithValue(
            MemoryCategoryRepository(store),
          ),
          exchangeRateRepositoryProvider.overrideWithValue(
            MemoryExchangeRateRepository(store),
          ),
          rateServiceProvider.overrideWithValue(rateService),
        ],
        child: TravelogApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  /// 滚动到可见后再点击（finder 可能匹配多个，取第一个）。
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    final target = finder.first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
  }

  /// 创建旅行并进入账本主页。
  Future<void> createTrip(WidgetTester tester, String title) async {
    await tester.tap(find.text('创建旅行'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, title);
    await tapVisible(tester, find.text('创建并进入账本'));
    await tester.pumpAndSettle();
  }

  /// 在自定义键盘中逐位输入金额。
  Future<void> tapAmount(WidgetTester tester, String amount) async {
    for (final character in amount.characters) {
      final suffix = character == '.' ? 'decimal' : character;
      await tester.tap(find.byKey(ValueKey('expense-key-$suffix')));
      await tester.pump();
    }
  }

  /// 记一笔：键盘输入金额 → 分类 →（可选备注）→ 保存。
  Future<void> addExpense(
    WidgetTester tester,
    String amount,
    String category, {
    String? note,
  }) async {
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapAmount(tester, amount);
    await tapVisible(tester, find.byKey(ValueKey('cat-$category')));
    await tester.pump();
    if (note != null) {
      await tester.tap(find.byKey(const ValueKey('note-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, note);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
    }
    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    // 等 SnackBar 消失，避免遮挡下一次记账的键盘
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  testWidgets('boots to home with empty state', (tester) async {
    await pumpApp(tester);
    expect(find.text('旅账'), findsOneWidget);
    expect(find.text('PERSONAL TRAVEL LEDGER'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.text('暂无旅行'), findsOneWidget);
  });

  testWidgets('create trip -> enter ledger -> quick entry 400 solo', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await createTrip(tester, '东京漫游');

    // 旅行主页只保留账目与洞察；报告由右上角导出进入。
    expect(find.text('总花费 · 我的份额'), findsOneWidget);
    expect(find.byKey(const ValueKey('chapter-账目')), findsOneWidget);
    expect(find.byKey(const ValueKey('chapter-洞察')), findsOneWidget);
    expect(find.byKey(const ValueKey('chapter-报告')), findsNothing);
    expect(find.byKey(const ValueKey('export-report-button')), findsOneWidget);
    expect(find.text('暂无账目'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapAmount(tester, '400');
    await tapVisible(tester, find.byKey(const ValueKey('cat-餐饮')));
    await tester.pump();
    expect(find.text('正餐'), findsOneWidget);
    await tapVisible(tester, find.text('正餐'));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    final mealCategory = store.categories.singleWhere((c) => c.name == '正餐');
    expect(store.expenses.single.categoryId, mealCategory.id);

    // 时间线出现这笔账（总览卡/日均/小计/账目行均显示该金额）
    expect(find.text('正餐'), findsWidgets);
    expect(find.text('¥400.00'), findsWidgets);
  });

  testWidgets('quick entry accumulates exactly and remembers category', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await createTrip(tester, '连加测试');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    // 零金额时保存键不可用，草稿页不会退出。
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pump();
    expect(store.expenses, isEmpty);
    expect(find.text('记下这一笔'), findsOneWidget);

    await tapAmount(tester, '400');
    await tester.tap(find.byKey(const ValueKey('expense-key-accumulate')));
    await tester.pump();
    expect(find.text('已累加 ¥400.00'), findsOneWidget);
    await tapAmount(tester, '25');
    expect(find.byKey(const ValueKey('amount-total')), findsOneWidget);
    expect(find.text('合计 ¥425.00'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('cat-住宿')));
    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pump();
    expect(store.expenses, isEmpty);
    expect(find.text('本次合计'), findsOneWidget);
    expect(find.text('425.00'), findsOneWidget);
    expect(find.text('记录支出'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    expect(store.expenses.single.amountMinor, 42500);

    // 下一笔保留上次大类，并直接展示它的子类。
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('酒店'), findsOneWidget);
  });

  testWidgets('quick entry keeps keypad reachable at 320px width', (
    tester,
  ) async {
    await pumpApp(tester, logicalSize: const Size(320, 640));
    await createTrip(tester, '窄屏测试');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('amount-display')), findsOneWidget);
    expect(find.byKey(const ValueKey('save-button')), findsOneWidget);
    for (final keyName in ['expense-key-1', 'expense-key-00', 'save-button']) {
      final keySize = tester.getSize(find.byKey(ValueKey(keyName)));
      expect(keySize.width, greaterThanOrEqualTo(48), reason: keyName);
      expect(keySize.height, greaterThanOrEqualTo(48), reason: keyName);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing initializes exact amount and preserves note draft', (
    tester,
  ) async {
    await pumpApp(tester);
    await createTrip(tester, '编辑测试');
    await addExpense(tester, '12.34', '餐饮', note: '晚饭');

    await tester.tap(find.textContaining('晚饭').first);
    await tester.pumpAndSettle();
    final amount = tester.widget<Text>(
      find.byKey(const ValueKey('amount-display')),
    );
    expect(amount.data, '12.34');

    await tapVisible(tester, find.byKey(const ValueKey('note-button')));
    await tester.pumpAndSettle();
    final noteField = tester.widget<TextField>(find.byType(TextField));
    expect(noteField.controller?.text, '晚饭');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('quick entry 400 split 4 ways records my share 100', (
    tester,
  ) async {
    await pumpApp(tester);

    await createTrip(tester, '分摊测试');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapAmount(tester, '400');
    await tapVisible(tester, find.byKey(const ValueKey('cat-餐饮')));
    await tester.pump();

    // 打开分摊 → 均摊 → 4 人
    await tapVisible(tester, find.text('AA 分摊 · 我独付'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('均摊'));
    await tester.pump();
    // 默认 2 人 → 加到 4 人
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    await tapVisible(tester, find.text('确定'));
    await tester.pumpAndSettle();

    // 预览：记入我的账本 ¥100.00
    expect(find.text('记入我的账本 ¥100.00'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    // 时间线：总额 400 + 我 100
    expect(find.text('¥400.00'), findsWidgets);
    expect(find.text('我 ¥100.00'), findsOneWidget);
  });

  testWidgets('report page shows totals after entries', (tester) async {
    await pumpApp(tester);

    await createTrip(tester, '报告测试');
    await addExpense(tester, '400', '餐饮', note: '晚饭');
    await addExpense(tester, '600', '住宿', note: '酒店');

    await tester.tap(find.byKey(const ValueKey('export-report-button')));
    await tester.pumpAndSettle();

    expect(find.text('旅行报告'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('report-template-minimal_bill')),
      findsOneWidget,
    );
    expect(find.textContaining('总花费（我的份额）'), findsOneWidget);
    expect(find.text('¥1,000.00'), findsWidgets);
    // 图片报告只展示分类汇总；逐笔备注只在 PDF 导出中出现。
    expect(find.text('晚饭'), findsNothing);
    expect(find.text('餐饮'), findsOneWidget);
  });

  testWidgets('created trip appears on home after navigating back', (
    tester,
  ) async {
    await pumpApp(tester);

    await createTrip(tester, '京都之行');

    // 返回首页
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // 首页必须显示刚创建的旅行（大卡片 + 列表各一次）
    expect(find.text('京都之行'), findsWidgets);
    expect(find.text('暂无旅行'), findsNothing);
  });

  testWidgets('auto-fetches exchange rate when selecting foreign currency', (
    tester,
  ) async {
    await pumpApp(tester);

    await createTrip(tester, '汇率测试');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapAmount(tester, '1000');
    await tapVisible(tester, find.byKey(const ValueKey('cat-餐饮')));
    await tester.pump();

    // 切到 JPY → 自动获取汇率（无感显示行）
    await tester.tap(find.byTooltip('币种'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('JPY').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('汇率 1 JPY = 0.05 CNY'), findsOneWidget);
    expect(find.textContaining('✓'), findsNothing); // 无提示，无感

    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // 时间线：¥1000 日元 ≈ ¥50.00
    expect(find.textContaining('≈ ¥50.00'), findsOneWidget);
  });

  testWidgets('currency manager: remove and re-add currencies', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('货币管理'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('日元 JPY'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('日元 JPY'), findsOneWidget);
    expect(find.text('人民币 CNY'), findsOneWidget);

    // 删除日元
    await tester.tap(find.byTooltip('删除 日元 JPY'));
    await tester.pumpAndSettle();
    expect(find.text('日元 JPY'), findsNothing);

    // 人民币不可删（无删除按钮）
    expect(find.byTooltip('删除 人民币 CNY'), findsNothing);

    // 添加回来（全球币种库：先搜国家名再点）
    await tester.tap(find.text('添加货币'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '日本');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('日元 JPY').last);
    await tester.pumpAndSettle();
    expect(find.text('日元 JPY'), findsOneWidget);
  });

  testWidgets('settings hub links to categories and about', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    // 正规入口式设置页：分组入口
    expect(find.text('默认币种'), findsOneWidget);
    expect(find.text('分类管理'), findsOneWidget);
    expect(find.text('货币管理'), findsOneWidget);
    expect(find.text('关于旅账'), findsOneWidget);

    // 分类管理子页
    await tester.tap(find.text('分类管理'));
    await tester.pumpAndSettle();
    expect(find.text('大交通'), findsOneWidget);
    expect(find.text('景点与活动'), findsOneWidget);
    expect(find.text('新分类'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 关于页：版本 + 更新记录
    await tester.tap(find.text('关于旅账'));
    await tester.pumpAndSettle();
    expect(find.textContaining('版本 0.1.4'), findsOneWidget);
    expect(find.text('更新记录'), findsOneWidget);
    expect(find.text('v0.2.0'), findsOneWidget); // 大版本重构置顶
    expect(find.text('当前'), findsOneWidget);
    // 早期版本条目已滚出视口（懒加载），滚动到底部验证
    await tester.scrollUntilVisible(find.text('v0.1.0'), 300);
    expect(find.text('v0.1.0'), findsOneWidget);
  });

  testWidgets('default currency picked by country search applies to new trip', (
    tester,
  ) async {
    await pumpApp(tester);

    // 设置 → 默认币种 → 搜"新西兰" → 新西兰元
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('默认币种'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新西兰');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('新西兰元 NZD'));
    await tester.pumpAndSettle();
    expect(find.text('新西兰元 NZD'), findsOneWidget);

    // 返回首页 → 新建旅行页显示默认币种
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('创建旅行'));
    await tester.pumpAndSettle();
    expect(find.textContaining('本币 新西兰元 NZD'), findsOneWidget);
  });

  testWidgets('category edit sheet changes subcategory icon and color', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('分类管理'));
    await tester.pumpAndSettle();

    // 展开 大交通，点"机票"打开编辑面板
    await tester.tap(find.text('大交通'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('机票'));
    await tester.pumpAndSettle();
    expect(find.textContaining('编辑「机票」'), findsOneWidget);

    // 更换图标为 🍜
    await tester.tap(find.text('更换图标'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('icon-🍜')));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // 更换颜色为 #EF4444，保存
    await tester.tap(find.byKey(const ValueKey('color-#EF4444')));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final jipiao = store.categories.firstWhere((c) => c.name == '机票');
    expect(jipiao.icon, '🍜');
    expect(jipiao.color, '#EF4444');
  });

  testWidgets('ledger menu renames trip title', (tester) async {
    await pumpApp(tester);
    await createTrip(tester, '东京漫游');

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('修改名称'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '关西之行');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    // 账本标题已更新
    expect(find.text('关西之行'), findsOneWidget);

    // 首页卡片同步更新
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('关西之行'), findsWidgets);
  });

  testWidgets('ledger menu archives and restores trip', (tester) async {
    await pumpApp(tester);
    await createTrip(tester, '归档测试');

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('归档（只读）'));
    await tester.pumpAndSettle();

    // 归档后只读：记账按钮消失
    expect(find.byType(FloatingActionButton), findsNothing);

    // 取消归档恢复
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消归档'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('ledger menu deletes trip back to home', (tester) async {
    await pumpApp(tester);
    await createTrip(tester, '删除测试');

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除旅行'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(find.text('暂无旅行'), findsOneWidget);
  });

  testWidgets('home groups trips under year-month header (iOS Notes style)', (
    tester,
  ) async {
    await pumpApp(tester);
    await createTrip(tester, '本月旅行');
    await tester.pageBack();
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(find.text('${now.year}年${now.month}月'), findsOneWidget);
    expect(find.text('本月旅行'), findsOneWidget);
  });

  testWidgets('stats tab shows summary and only categories with amount', (
    tester,
  ) async {
    await pumpApp(tester);
    await createTrip(tester, '统计测试');
    await addExpense(tester, '400', '餐饮', note: '晚饭');
    await addExpense(tester, '600', '住宿', note: '酒店');

    await tester.tap(find.byKey(const ValueKey('chapter-洞察')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('洞察，当前章节'), findsOneWidget);

    // 两个统计口径均可切换，不显示自动生成的结论文案。
    expect(find.textContaining('这趟旅行花得最多'), findsNothing);
    expect(find.bySemanticsLabel('我的份额，当前口径'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('账单总额'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('账单总额，当前口径'), findsOneWidget);

    // 关键数字 + 全部非零类别 + 趋势
    expect(find.textContaining('花最多'), findsWidgets);
    expect(find.textContaining('单笔最高'), findsWidgets);
    expect(find.text('分类占比'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('每日趋势'),
      220,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('每日趋势'), findsOneWidget);

    // 有金额的类别显示
    expect(find.text('餐饮'), findsWidgets);
    expect(find.text('住宿'), findsWidgets);
    // 金额为 0 的类别不显示
    expect(find.text('大交通'), findsNothing);
    expect(find.text('纪念品'), findsNothing);
  });

  testWidgets('stats category drilldown: subcategories + note fallback', (
    tester,
  ) async {
    await pumpApp(tester);
    await createTrip(tester, '下钻测试');
    // 直接记在大类「餐饮」上，带备注（无小类别）
    await addExpense(tester, '400', '餐饮', note: '拉面');
    // 记到小类别「正餐」
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapAmount(tester, '250');
    await tapVisible(tester, find.byKey(const ValueKey('cat-餐饮')));
    await tester.pump();
    await tapVisible(tester, find.text('正餐'));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('chapter-洞察')));
    await tester.pumpAndSettle();

    // 展开前看不到备注
    expect(find.text('拉面'), findsNothing);

    // 点「餐饮」展开：有金额的小类别 + 无小类别账目（备注兜底）
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -360));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('餐饮'));
    await tester.pumpAndSettle();
    expect(find.text('拉面'), findsOneWidget, reason: '无小类别 → 显示备注');
    expect(find.text('正餐'), findsOneWidget, reason: '有金额的小类别合计行');
    expect(find.text('小吃零食'), findsNothing, reason: '¥0 小类别不显示');

    // 再点收起
    await tapVisible(tester, find.text('餐饮'));
    await tester.pumpAndSettle();
    expect(find.text('拉面'), findsNothing);
  });
}
