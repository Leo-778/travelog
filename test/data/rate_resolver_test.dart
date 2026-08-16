import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:travelog/data/rate_resolver.dart';
import 'package:travelog/data/rate_service.dart';
import 'package:travelog/data/repositories/memory_repositories.dart';

void main() {
  late MemoryStore store;
  late MemoryExchangeRateRepository repo;
  late RateResolver resolver;
  var requestCount = 0;

  ExchangeRateService makeNetwork(double jpyRate) {
    return ExchangeRateService(
      client: MockClient((request) async {
        requestCount++;
        return http.Response(
          '{"result":"success","rates":{"JPY":$jpyRate}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  }

  setUp(() {
    store = MemoryStore()..seedPresetCategories();
    repo = MemoryExchangeRateRepository(store);
    requestCount = 0;
    resolver = RateResolver(network: makeNetwork(20.0), repository: repo);
  });

  test('no cache: fetches from network and stores to db', () async {
    final rate = await resolver.resolveWithRefresh(
        tripId: 1, from: 'JPY', to: 'CNY');
    expect(rate, closeTo(0.05, 1e-9));
    expect(await repo.getRate(1, 'JPY'), closeTo(0.05, 1e-9));
    expect(requestCount, 1);
  });

  test('db cache: returns instantly and silently refreshes in background',
      () async {
    await repo.upsert(1, 'JPY', 0.04); // 旧缓存

    double? refreshed;
    final rate = await resolver.resolveWithRefresh(
      tripId: 1,
      from: 'JPY',
      to: 'CNY',
      onRefresh: (r) => refreshed = r,
    );

    // 立即返回旧缓存，无阻塞
    expect(rate, closeTo(0.04, 1e-9));

    // 后台刷新完成后：回调新值、表更新
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(refreshed, closeTo(0.05, 1e-9));
    expect(await repo.getRate(1, 'JPY'), closeTo(0.05, 1e-9));
    expect(requestCount, 1);
  });

  test('fresh memory cache: no network at all', () async {
    final first = await resolver.resolveWithRefresh(
        tripId: 1, from: 'JPY', to: 'CNY');
    expect(first, closeTo(0.05, 1e-9));
    expect(requestCount, 1);

    // 立刻再次解析：内存新鲜 → 零网络请求
    final second = await resolver.resolveWithRefresh(
        tripId: 1, from: 'JPY', to: 'CNY');
    expect(second, closeTo(0.05, 1e-9));
    expect(requestCount, 1, reason: 'fresh cache must not hit network');
  });

  test('network failure with db cache: still returns cached value',
      () async {
    await repo.upsert(1, 'JPY', 0.04);
    resolver = RateResolver(
      network: ExchangeRateService(
        client: MockClient((request) async => http.Response('', 500)),
      ),
      repository: repo,
    );

    final rate = await resolver.resolveWithRefresh(
        tripId: 1, from: 'JPY', to: 'CNY');
    expect(rate, closeTo(0.04, 1e-9), reason: 'fallback to stale cache');
  });
}
