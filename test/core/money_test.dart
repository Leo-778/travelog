import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/money.dart';

void main() {
  group('convertToBase', () {
    test('rate 1 returns amount unchanged', () {
      expect(convertToBase(40000, 1.0), 40000);
    });

    test('JPY 4800 at rate 0.05 converts to 240.00', () {
      expect(convertToBase(480000, 0.05), 24000);
    });

    test('rounds down below .5 boundary', () {
      expect(convertToBase(1005, 0.05), 50); // 50.25 -> 50
      expect(convertToBase(1007, 0.05), 50); // 50.35 -> 50
    });

    test('rounds up above .5 boundary', () {
      expect(convertToBase(1015, 0.05), 51); // 50.75 -> 51
    });

    test('zero amount is allowed', () {
      expect(convertToBase(0, 7.123456), 0);
    });

    test('negative amount throws', () {
      expect(() => convertToBase(-100, 1.0), throwsArgumentError);
    });

    test('non-positive rate throws', () {
      expect(() => convertToBase(100, 0), throwsArgumentError);
      expect(() => convertToBase(100, -0.05), throwsArgumentError);
    });
  });
}
