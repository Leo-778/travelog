import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/app/theme.dart';
import 'package:travelog/features/ledger/expense_keypad.dart';

void main() {
  testWidgets('keypad dispatches digits and exposes semantic labels', (
    tester,
  ) async {
    final pressed = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Scaffold(
          body: ExpenseKeypad(
            onDigit: pressed.add,
            onDecimal: () => pressed.add('.'),
            onBackspace: () => pressed.add('backspace'),
            onAccumulate: () => pressed.add('plus'),
            onSave: () => pressed.add('save'),
            canAccumulate: true,
            canSave: true,
            saving: false,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('expense-key-4')));
    await tester.tap(find.byKey(const ValueKey('expense-key-accumulate')));
    await tester.tap(find.byKey(const ValueKey('save-button')));

    expect(pressed, ['4', 'plus', 'save']);
    expect(find.bySemanticsLabel('删除一位'), findsOneWidget);
  });

  testWidgets(
    'disabled save does not dispatch and all keys remain tappable size',
    (tester) async {
      var saves = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: Scaffold(
            body: ExpenseKeypad(
              onDigit: (_) {},
              onDecimal: () {},
              onBackspace: () {},
              onAccumulate: () {},
              onSave: () => saves++,
              canAccumulate: false,
              canSave: false,
              saving: false,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('save-button')));
      expect(saves, 0);
      expect(find.bySemanticsLabel('保存这笔'), findsOneWidget);
      for (final keyName in [
        'expense-key-0',
        'expense-key-00',
        'expense-key-decimal',
        'expense-key-backspace',
        'expense-key-accumulate',
        'save-button',
      ]) {
        final size = tester.getSize(find.byKey(ValueKey(keyName)));
        expect(size.width, greaterThanOrEqualTo(48), reason: keyName);
        expect(size.height, greaterThanOrEqualTo(48), reason: keyName);
      }
    },
  );

  testWidgets('saving state replaces save label with progress', (tester) async {
    var saves = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        darkTheme: buildAppTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: ExpenseKeypad(
            onDigit: (_) {},
            onDecimal: () {},
            onBackspace: () {},
            onAccumulate: () {},
            onSave: () => saves++,
            canAccumulate: true,
            canSave: true,
            saving: true,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('expense-save-progress')), findsOneWidget);
    expect(find.bySemanticsLabel('正在保存'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save-button')));
    expect(saves, 0);
  });
}
