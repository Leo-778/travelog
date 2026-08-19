/// Deterministic state for the quick-entry amount keypad.
///
/// Amounts are composed and exposed exclusively as integer minor units. No
/// floating-point conversion is used, so decimal input remains exact.
library;

import 'package:flutter/foundation.dart';

class ExpenseAmountComposer extends ChangeNotifier {
  ExpenseAmountComposer({int initialMinor = 0})
    : assert(initialMinor >= 0),
      _input = initialMinor == 0 ? '' : _inputFromMinor(initialMinor);

  static const _maximumDigits = 9;

  String _input;
  int _pendingMinor = 0;
  bool _isSummed = false;

  String get input => _input;

  String get displayText => _input.isEmpty ? '0' : _input;

  int get currentMinor => _minorFromInput(_input);

  int get pendingMinor => _pendingMinor;

  int get totalMinor => _pendingMinor + currentMinor;

  bool get hasPending => _pendingMinor > 0;

  /// Whether accumulated terms were collapsed into the visible total. This
  /// creates a deliberate confirmation step before persistence.
  bool get isSummed => _isSummed;

  void pressDigit(String digit) {
    assert(RegExp(r'^(?:\d|00)$').hasMatch(digit));
    if (!RegExp(r'^(?:\d|00)$').hasMatch(digit)) return;

    final currentDigitCount = _input.replaceAll('.', '').length;
    final digitCapacity = _maximumDigits - currentDigitCount;
    if (digitCapacity <= 0) return;

    var accepted = digit.substring(0, digit.length.clamp(0, digitCapacity));
    final decimalIndex = _input.indexOf('.');
    if (decimalIndex >= 0) {
      final fractionLength = _input.length - decimalIndex - 1;
      final fractionCapacity = 2 - fractionLength;
      if (fractionCapacity <= 0) return;
      accepted = accepted.substring(
        0,
        accepted.length.clamp(0, fractionCapacity),
      );
    }
    if (accepted.isEmpty) return;

    final next = _appendDigits(_input, accepted);
    if (next == _input) return;
    _isSummed = false;
    _input = next;
    notifyListeners();
  }

  void pressDecimal() {
    if (_input.contains('.')) return;
    _isSummed = false;
    _input = _input.isEmpty ? '0.' : '$_input.';
    notifyListeners();
  }

  void backspace() {
    if (_input.isEmpty) return;
    _isSummed = false;
    _input = _input.substring(0, _input.length - 1);
    notifyListeners();
  }

  bool accumulate() {
    final amount = currentMinor;
    if (amount <= 0) return false;
    _isSummed = false;
    _pendingMinor += amount;
    _input = '';
    notifyListeners();
    return true;
  }

  void clearPending() {
    if (_pendingMinor == 0) return;
    _isSummed = false;
    _pendingMinor = 0;
    notifyListeners();
  }

  /// Replaces the editable term and pending subtotal with their exact sum.
  /// Returns false when no accumulated subtotal needs confirmation.
  bool revealSum() {
    if (_pendingMinor <= 0 || totalMinor <= 0) return false;
    final sum = totalMinor;
    _pendingMinor = 0;
    _input = _inputFromMinor(sum);
    _isSummed = true;
    notifyListeners();
    return true;
  }

  static String _appendDigits(String input, String digits) {
    if (input.contains('.')) return '$input$digits';
    if (input.isEmpty || input == '0') {
      final normalized = digits.replaceFirst(RegExp(r'^0+'), '');
      return normalized.isEmpty ? '0' : normalized;
    }
    return '$input$digits';
  }

  static int _minorFromInput(String input) {
    if (input.isEmpty) return 0;
    final parts = input.split('.');
    final whole = parts.first.isEmpty ? 0 : int.parse(parts.first);
    final fraction = parts.length == 1 || parts[1].isEmpty
        ? 0
        : int.parse(parts[1].padRight(2, '0'));
    return whole * 100 + fraction;
  }

  static String _inputFromMinor(int minor) {
    final whole = minor ~/ 100;
    final fraction = (minor % 100).toString().padLeft(2, '0');
    return '$whole.$fraction';
  }
}
