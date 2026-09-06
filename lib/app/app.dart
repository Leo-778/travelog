/// 旅账 App 壳：主题（浅/深 token 体系）+ 路由。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers.dart';
import '../features/trips/start_page.dart';
import '../features/trips/trip_details_page.dart';
import 'package:go_router/go_router.dart';

import '../features/ledger/ledger_page.dart';
import '../features/ledger/report_page.dart';
import '../features/settings/about_page.dart';
import '../features/settings/app_settings_page.dart';
import '../features/settings/category_settings_page.dart';
import '../features/settings/currency_settings_page.dart';
import '../features/trips/home_page.dart';
import '../features/trips/trip_create_page.dart';
import 'theme.dart';

GoRouter createAppRouter() => GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const StartPage()),
    GoRoute(path: '/trips', builder: (context, state) => const HomePage()),
    GoRoute(
      path: '/trip/:id/details',
      builder: (context, state) =>
          TripDetailsPage(tripId: int.parse(state.pathParameters['id']!)),
    ),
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

class TravelogApp extends ConsumerWidget {
  const TravelogApp({super.key, this.router});

  /// 测试时传入独立实例，避免全局 router 的状态污染。
  final GoRouter? router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '旅账',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(appearanceProvider),
      routerConfig: router ?? appRouter,
    );
  }
}
