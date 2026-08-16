/// 金额折算：原币种（分）× 汇率 → 本币（分）。
library;

/// 将原币种金额折算为本币金额，四舍五入到分。
///
/// - [amountMinor]：原币种金额（分），必须 >= 0
/// - [rate]：汇率（1 外币 = ? 本币），必须 > 0 且有限
int convertToBase(int amountMinor, double rate) {
  if (amountMinor < 0) {
    throw ArgumentError.value(
      amountMinor,
      'amountMinor',
      'must be >= 0',
    );
  }
  if (!(rate > 0) || !rate.isFinite) {
    throw ArgumentError.value(rate, 'rate', 'must be a finite number > 0');
  }
  return (amountMinor * rate).round();
}
