/// 旅账 App 壳：主题 + 路由。
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/ledger/ledger_page.dart';
import '../features/ledger/report_page.dart';
import '../features/settings/about_page.dart';
import '../features/settings/app_settings_page.dart';
import '../features/settings/category_settings_page.dart';
import '../features/settings/currency_settings_page.dart';
import '../features/trips/home_page.dart';
import '../features/trips/trip_create_page.dart';

GoRouter createAppRouter() => GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomePage()),
        GoRoute(
          path: '/trip/new',
          builder: (context, state) => const TripCreatePage(),
        ),
        GoRoute(
          path: '/trip/:id',
          builder: (context, state) =>
              LedgerPage(tripId: int.parse(state.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/trip/:id/report',
          builder: (context, state) =>
              ReportPage(tripId: int.parse(state.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const AppSettingsPage(),
        ),
        GoRoute(
          path: '/settings/categories',
          builder: (context, state) => const CategorySettingsPage(),
        ),
        GoRoute(
          path: '/settings/currencies',
          builder: (context, state) => const CurrencySettingsPage(),
        ),
        GoRoute(
          path: '/settings/about',
          builder: (context, state) => const AboutPage(),
        ),
      ],
    );

final appRouter = createAppRouter();

class TravelogApp extends StatelessWidget {
  const TravelogApp({super.key, this.router});

  /// 测试时传入独立实例，避免全局 router 的状态污染。
  final GoRouter? router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '旅账',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00897B)),
        scaffoldBackgroundColor: const Color(0xFFF6F7F9),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      routerConfig: router ?? appRouter,
    );
  }
}
