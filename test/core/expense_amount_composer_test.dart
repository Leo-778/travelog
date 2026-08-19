import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/features/ledger/expense_amount_composer.dart';

void main() {
  test('digits and decimal produce exact minor units', () {
    final composer = ExpenseAmountComposer();

    composer.pressDigit('1');
    composer.pressDigit('2');
    composer.pressDecimal();
    composer.pressDigit('3');
    composer.pressDigit('4');
    composer.pressDigit('9');

    expect(composer.displayText, '12.34');
    expect(composer.totalMinor, 1234);
  });

  test('accumulate keeps exact pending total and clears current input', () {
    final composer = ExpenseAmountComposer();

    composer.pressDigit('5');
    composer.pressDigit('0');
    expect(composer.accumulate(), isTrue);
    composer.pressDigit('2');
    composer.pressDigit('5');

    expect(composer.pendingMinor, 5000);
    expect(composer.totalMinor, 7500);
    composer.clearPending();
    expect(composer.totalMinor, 2500);
  });

  test('decimal and backspace keep a valid editable input', () {
    final composer = ExpenseAmountComposer();

    composer.pressDecimal();
    composer.pressDecimal();
    composer.pressDigit('3');
    composer.pressDigit('4');
    composer.pressDigit('5');
    expect(composer.input, '0.34');

    composer.backspace();
    composer.backspace();
    composer.backspace();
    composer.backspace();
    expect(composer.input, isEmpty);
    expect(composer.displayText, '0');
    expect(composer.totalMinor, 0);
  });

  test('leading zero and double-zero key are normalized', () {
    final composer = ExpenseAmountComposer();

    composer.pressDigit('0');
    composer.pressDigit('00');
    expect(composer.input, '0');
    composer.pressDigit('5');
    composer.pressDigit('00');

    expect(composer.input, '500');
    expect(composer.totalMinor, 50000);
  });

  test('input accepts no more than nine numeric digits', () {
    final composer = ExpenseAmountComposer();

    for (final digit in '1234567890'.split('')) {
      composer.pressDigit(digit);
    }

    expect(composer.input, '123456789');
  });

  test('zero cannot be accumulated and does not notify listeners', () {
    final composer = ExpenseAmountComposer();
    var notifications = 0;
    composer.addListener(() => notifications++);

    expect(composer.accumulate(), isFalse);
    composer.pressDigit('0');
    expect(composer.accumulate(), isFalse);

    expect(notifications, 1);
    expect(composer.hasPending, isFalse);
  });

  test('edit initialization is exact and has no thousands separators', () {
    final composer = ExpenseAmountComposer(initialMinor: 1234567);

    expect(composer.input, '12345.67');
    expect(composer.currentMinor, 1234567);
    expect(composer.totalMinor, 1234567);
  });

  test('pending reset retains current input and notifies once', () {
    final composer = ExpenseAmountComposer();
    composer.pressDigit('8');
    expect(composer.accumulate(), isTrue);
    composer.pressDigit('2');
    var notifications = 0;
    composer.addListener(() => notifications++);

    composer.clearPending();
    composer.clearPending();

    expect(composer.hasPending, isFalse);
    expect(composer.currentMinor, 200);
    expect(composer.totalMinor, 200);
    expect(notifications, 1);
  });

  test(
    'first confirmation reveals exact sum and editing clears confirmation',
    () {
      final composer = ExpenseAmountComposer();
      composer.pressDigit('5');
      composer.pressDigit('5');
      expect(composer.accumulate(), isTrue);
      composer.pressDigit('8');
      composer.pressDigit('8');

      expect(composer.revealSum(), isTrue);
      expect(composer.displayText, '143.00');
      expect(composer.totalMinor, 14300);
      expect(composer.hasPending, isFalse);
      expect(composer.isSummed, isTrue);

      composer.backspace();
      expect(composer.isSummed, isFalse);
    },
  );
}
