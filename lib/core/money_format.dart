/// 金额格式化：最小货币单位（分）→ 展示字符串。
///
/// 纯整数运算，无浮点误差。
library;

const currencySymbols = <String, String>{
  'CNY': '¥',
  'JPY': '¥',
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'HKD': 'HK\$',
  'TWD': 'NT\$',
  'KRW': '₩',
  'THB': '฿',
  'SGD': 'S\$',
};

/// 12345 -> '123.45'；0 -> '0.00'；大额整数部分千分位：1234567 -> '12,345.67'
String formatMinor(int minor) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  final whole = (abs ~/ 100).toString();
  final frac = (abs % 100).toString().padLeft(2, '0');
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  return '$sign$buf.$frac';
}

/// 带货币符号：12345, CNY -> '¥123.45'
String formatMoney(int minor, String currency) {
  final symbol = currencySymbols[currency] ?? '$currency ';
  return '$symbol${formatMinor(minor)}';
}

/// 汇率展示：最多 6 位小数，去除末尾 0。
String formatRate(double rate) {
  var s = rate.toStringAsFixed(6);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}
