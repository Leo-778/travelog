/// 分摊计算：均摊 / 自定义。
library;

/// 均摊结果。
///
/// [others] 为除我以外每人的份额（均相等），
/// 不可整除的余数**全部由我承接**，
/// 保证 `myShareMinor + sum(others) == total` 恒成立。
class SplitEqualResult {
  const SplitEqualResult({
    required this.perPersonMinor,
    required this.others,
    required this.myShareMinor,
  });

  final int perPersonMinor;
  final List<int> others;
  final int myShareMinor;
}

/// 均摊 N 人（含我）。
///
/// - [totalMinor]：总额（本币，分），必须 >= 0
/// - [n]：人数，1..99；n == 1 时等价 solo
SplitEqualResult splitEqual(int totalMinor, int n) {
  if (totalMinor < 0) {
    throw ArgumentError.value(totalMinor, 'totalMinor', 'must be >= 0');
  }
  if (n < 1 || n > 99) {
    throw ArgumentError.value(n, 'n', 'must be 1..99');
  }
  if (n == 1) {
    return SplitEqualResult(
      perPersonMinor: totalMinor,
      others: const [],
      myShareMinor: totalMinor,
    );
  }
  final per = totalMinor ~/ n;
  final myShare = totalMinor - per * (n - 1);
  return SplitEqualResult(
    perPersonMinor: per,
    others: List<int>.filled(n - 1, per),
    myShareMinor: myShare,
  );
}

/// 自定义分摊：我的份额 = 总额 − 其他人份额之和。
///
/// - [totalMinor]：总额（本币，分），必须 >= 0
/// - [otherSharesMinor]：除我以外每人的份额（分），每项 >= 0，
///   总和不得超过总额（误差为 0，因为使用整数分）。
/// 返回我的份额（分）。
int splitCustom(int totalMinor, List<int> otherSharesMinor) {
  if (totalMinor < 0) {
    throw ArgumentError.value(totalMinor, 'totalMinor', 'must be >= 0');
  }
  var sum = 0;
  for (final share in otherSharesMinor) {
    if (share < 0) {
      throw ArgumentError.value(share, 'otherSharesMinor', 'must be >= 0');
    }
    sum += share;
  }
  if (sum > totalMinor) {
    throw ArgumentError(
      'sum of other shares ($sum) exceeds total ($totalMinor)',
    );
  }
  return totalMinor - sum;
}
