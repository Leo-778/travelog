/// 汇率解析器：缓存优先 + 后台静默刷新（stale-while-revalidate）。
///
/// 流程：
/// 1. 内存缓存新鲜（< 10 分钟）→ 直接返回，不联网
/// 2. 内存/数据库有旧缓存 → 立即返回旧值，同时后台静默联网刷新，
///    成功后更新缓存并通知 [onRefresh]
/// 3. 无任何缓存 → 联网获取（阻塞等待）
///
/// 对用户全程无感：有缓存时选币种立刻可记账，汇率在后台悄悄更新。
library;

import 'repositories/exchange_rate_repository.dart';
import 'rate_service.dart';

/// 静默刷新节流窗口：缓存新鲜期内不重复联网。
const refreshThrottle = Duration(minutes: 10);

class RateResolver {
  RateResolver({required this.network, required this.repository});

  final ExchangeRateService network;
  final ExchangeRateRepository repository;

  final _memory = <String, ({double rate, DateTime fetchedAt})>{};
  final _inflight = <String>{};

  /// 解析汇率：1 [from] = ? [to]（如 JPY→CNY）。
  ///
  /// 后台刷新成功且当前仍在使用该币种时回调 [onRefresh]（新汇率）。
  Future<double> resolveWithRefresh({
    required int tripId,
    required String from,
    required String to,
    void Function(double newRate)? onRefresh,
  }) async {
    final key = '$tripId:$from->$to';
    final now = DateTime.now();

    // 1. 内存缓存
    final mem = _memory[key];
    if (mem != null) {
      if (now.difference(mem.fetchedAt) < refreshThrottle) {
        return mem.rate; // 新鲜，不刷新
      }
      _refreshInBackground(tripId, from, to, key, onRefresh);
      return mem.rate; // 旧值先顶上，后台更新
    }

    // 2. 数据库缓存（跨启动）
    final cached = await repository.getRate(tripId, from);
    if (cached != null) {
      _memory[key] = (rate: cached, fetchedAt: now);
      _refreshInBackground(tripId, from, to, key, onRefresh);
      return cached;
    }

    // 3. 无缓存：联网（阻塞）
    final rate = await network.fetchRate(from: from, to: to);
    _memory[key] = (rate: rate, fetchedAt: DateTime.now());
    await repository.upsert(tripId, from, rate);
    return rate;
  }

  Future<void> _refreshInBackground(
    int tripId,
    String from,
    String to,
    String key,
    void Function(double newRate)? onRefresh,
  ) async {
    if (!_inflight.add(key)) return; // 已有刷新在进行
    try {
      final rate = await network.fetchRate(from: from, to: to);
      _memory[key] = (rate: rate, fetchedAt: DateTime.now());
      await repository.upsert(tripId, from, rate);
      onRefresh?.call(rate);
    } catch (_) {
      // 静默：保留旧缓存，不打扰用户
    } finally {
      _inflight.remove(key);
    }
  }
}
