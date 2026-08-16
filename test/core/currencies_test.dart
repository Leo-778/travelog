import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/currencies.dart';

void main() {
  group('currencies', () {
    test('covers all world regions (150+)', () {
      expect(allCurrencies.length, greaterThanOrEqualTo(150));
      // 代码唯一
      final codes = allCurrencies.map((c) => c.code).toSet();
      expect(codes.length, allCurrencies.length);
    });

    test('zhNameOf resolves known codes, falls back to code', () {
      expect(zhNameOf('CNY'), '人民币');
      expect(zhNameOf('NZD'), '新西兰元');
      expect(zhNameOf('XXX'), 'XXX');
    });

    test('search by country name: 新西兰 -> NZD', () {
      final results = searchCurrencies('新西兰');
      expect(results.any((c) => c.code == 'NZD'), isTrue);
    });

    test('search by country name: 日本 -> JPY, 德国 -> EUR', () {
      expect(searchCurrencies('日本').any((c) => c.code == 'JPY'), isTrue);
      expect(searchCurrencies('德国').any((c) => c.code == 'EUR'), isTrue);
    });

    test('search by chinese name and code (case-insensitive)', () {
      expect(searchCurrencies('日元').any((c) => c.code == 'JPY'), isTrue);
      expect(searchCurrencies('nzd').any((c) => c.code == 'NZD'), isTrue);
      expect(searchCurrencies('KRW').any((c) => c.code == 'KRW'), isTrue);
    });

    test('search 比索 matches multiple currencies', () {
      final results = searchCurrencies('比索');
      expect(results.length, greaterThan(1));
      expect(results.any((c) => c.code == 'PHP'), isTrue);
      expect(results.any((c) => c.code == 'MXN'), isTrue);
    });

    test('empty query returns all; no-match returns empty', () {
      expect(searchCurrencies(''), allCurrencies);
      expect(searchCurrencies('不存在的国家XYZ'), isEmpty);
    });

    test('default enabled keeps CNY', () {
      expect(defaultEnabledCurrencies.contains('CNY'), isTrue);
    });
  });
}
