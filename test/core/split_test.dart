import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/split.dart';

void main() {
  group('splitEqual', () {
    test('400.00 across 4 people -> 100.00 each', () {
      final r = splitEqual(40000, 4);
      expect(r.perPersonMinor, 10000);
      expect(r.myShareMinor, 10000);
      expect(r.others, [10000, 10000, 10000]);
    });

    test('400.00 across 3 people -> remainder goes to me', () {
      final r = splitEqual(40000, 3);
      expect(r.perPersonMinor, 13333);
      expect(r.myShareMinor, 13334);
      expect(r.others, [13333, 13333]);
    });

    test('1.00 across 3 people -> 33, 33, 34', () {
      final r = splitEqual(100, 3);
      expect(r.perPersonMinor, 33);
      expect(r.myShareMinor, 34);
      expect(r.others, [33, 33]);
    });

    test('n == 1 degrades to solo', () {
      final r = splitEqual(40000, 1);
      expect(r.myShareMinor, 40000);
      expect(r.others, isEmpty);
    });

    test('invalid n throws', () {
      expect(() => splitEqual(40000, 0), throwsArgumentError);
      expect(() => splitEqual(40000, -2), throwsArgumentError);
      expect(() => splitEqual(40000, 100), throwsArgumentError);
    });

    test('negative total throws', () {
      expect(() => splitEqual(-1, 4), throwsArgumentError);
    });

    test('property: shares always sum to total (sweep)', () {
      for (var total = 0; total <= 100000; total += 7) {
        for (var n = 2; n <= 99; n++) {
          final r = splitEqual(total, n);
          final sum = r.myShareMinor + r.others.fold<int>(0, (a, b) => a + b);
          expect(sum, total, reason: 'total=$total n=$n');
        }
      }
    });

    test('property: entire remainder lands on my share', () {
      for (var total = 0; total <= 10000; total++) {
        for (var n = 2; n <= 20; n++) {
          final r = splitEqual(total, n);
          expect(
            r.myShareMinor - r.perPersonMinor,
            total % n,
            reason: 'total=$total n=$n',
          );
          expect(r.myShareMinor, greaterThanOrEqualTo(r.perPersonMinor));
        }
      }
    });
  });

  group('splitCustom', () {
    test('computes my share as the remainder', () {
      expect(splitCustom(40000, [10000, 10000, 10000]), 10000);
    });

    test('taxi 60.00, I pay 30.00', () {
      expect(splitCustom(6000, [3000]), 3000);
    });

    test('no other shares -> equivalent to solo', () {
      expect(splitCustom(40000, const []), 40000);
    });

    test('others covering the full total -> my share 0 is allowed', () {
      expect(splitCustom(40000, [40000]), 0);
    });

    test('sum exceeding total throws', () {
      expect(() => splitCustom(40000, [30000, 15000]), throwsArgumentError);
    });

    test('negative share throws', () {
      expect(() => splitCustom(40000, [-100]), throwsArgumentError);
    });

    test('negative total throws', () {
      expect(() => splitCustom(-1, const []), throwsArgumentError);
    });
  });
}
