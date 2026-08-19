# UI Foundation and Quick Entry Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the shared visual foundation and replace the current system-keyboard expense form with the approved one-screen custom-keypad quick-entry experience.

**Architecture:** Keep repositories, Riverpod providers, routes, and domain models unchanged. Introduce a small `lib/ui` foundation, extract deterministic amount composition and entry widgets from the 1,022-line page, then reconnect the existing save/rate/split behavior through the rebuilt page.

**Tech Stack:** Flutter 3.38, Dart 3.10, Material 3 primitives, flutter_riverpod, flutter_test.

## Global Constraints

- Preserve integer minor-unit money storage and existing repository interfaces.
- Preserve SQLite/web-memory dependency injection and the pinned `sqlite3: 2.4.6` override.
- Use platform system fonts; body and labels must not be smaller than 12px.
- Support light/dark themes, `textScaler` through 2.0, reduced motion, and 48×48 minimum touch targets.
- Do not expose stock Material visual styling; retain Flutter semantics, focus, safe area, and back behavior.
- Existing unrelated working-tree changes must not be overwritten or committed.
- Automated checks are regression guards; final visual and tactile acceptance happens on the user's phone.

This is implementation subproject 1 of 4. The remaining subprojects are `trip-ledger-and-insights`, `report-templates-and-exports`, and `home-and-settings`.

---

## File Structure

- `lib/ui/foundation/travel_tokens.dart` — spacing, radii, motion, touch-size constants.
- `lib/app/theme.dart` — semantic light/dark colors and Flutter theme assembly; keeps the existing `appColors()` API for gradual migration.
- `lib/features/ledger/expense_amount_composer.dart` — pure deterministic custom-keypad state.
- `lib/features/ledger/expense_keypad.dart` — semantic custom keypad and save key.
- `lib/features/ledger/expense_category_picker.dart` — reusable top/subcategory selector extracted from the page.
- `lib/features/ledger/expense_entry_page.dart` — orchestration, exchange-rate, split, date, note, persistence, and responsive composition.
- `test/core/expense_amount_composer_test.dart` — amount-entry and accumulation unit tests.
- `test/widget/expense_keypad_test.dart` — keypad semantics, key dispatch, and save enablement.
- `test/widget/smoke_test.dart` — end-to-end entry helper and preserved user flows.

### Task 1: Establish the UI foundation

**Files:**
- Create: `lib/ui/foundation/travel_tokens.dart`
- Modify: `lib/app/theme.dart`
- Create: `test/widget/theme_test.dart`

**Interfaces:**
- Produces: `TravelSpacing`, `TravelRadii`, `TravelMotion`, `TravelTouch.minimum`, the existing `AppColors`, `appColors(BuildContext)`, `buildAppTheme(Brightness)`, and `TabularText.tabular`.
- Consumes: Flutter `ThemeExtension`, `ThemeData`, and `MediaQuery.disableAnimations` at component call sites.

- [ ] **Step 1: Write the failing theme test**

```dart
testWidgets('travel theme exposes warm semantic colors in both modes',
    (tester) async {
  for (final brightness in Brightness.values) {
    late AppColors colors;
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(brightness),
      home: Builder(builder: (context) {
        colors = appColors(context);
        return const SizedBox();
      }),
    ));
    expect(colors.paper, brightness == Brightness.light
        ? const Color(0xFFF7F2E9)
        : const Color(0xFF171410));
    expect(Theme.of(tester.element(find.byType(SizedBox))).textTheme.bodyMedium!
        .fontSize, greaterThanOrEqualTo(14));
  }
});
```

- [ ] **Step 2: Run the test and verify it fails on the old palette**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/theme_test.dart`

Expected: FAIL because the current paper colors are `#FAFAF9` and `#0E1114`.

- [ ] **Step 3: Add exact foundation constants**

```dart
abstract final class TravelSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class TravelRadii {
  static const control = 10.0;
  static const tile = 14.0;
  static const panel = 18.0;
  static const dock = 24.0;
}

abstract final class TravelMotion {
  static const press = Duration(milliseconds: 120);
  static const control = Duration(milliseconds: 180);
  static const overlay = Duration(milliseconds: 240);
}

abstract final class TravelTouch {
  static const minimum = 48.0;
}
```

- [ ] **Step 4: Replace the theme palette and normalize component styling**

Keep the `AppColors` public fields so existing screens compile. Use the approved exact colors, a system-font `TextTheme`, 48px button heights, warm surfaces, 14px default body text, and non-stock shapes for buttons, chips, dialogs, sheets, cards, and inputs.

- [ ] **Step 5: Run theme and full regression tests**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/theme_test.dart`

Expected: PASS.

Run: `/Users/caojianing/flutter/bin/flutter analyze`

Expected: `No issues found!`.

- [ ] **Step 6: Commit the foundation**

```bash
git add lib/ui/foundation/travel_tokens.dart lib/app/theme.dart test/widget/theme_test.dart
git commit -m "feat(ui): establish travel design foundation"
```

### Task 2: Create deterministic amount composition

**Files:**
- Create: `lib/features/ledger/expense_amount_composer.dart`
- Create: `test/core/expense_amount_composer_test.dart`

**Interfaces:**
- Produces: `ExpenseAmountComposer({int initialMinor = 0})`, `input`, `displayText`, `currentMinor`, `pendingMinor`, `totalMinor`, `hasPending`, `pressDigit(String)`, `pressDecimal()`, `backspace()`, `accumulate()`, and `clearPending()`.
- Consumes: no Flutter UI and no repository; `ChangeNotifier` is the only Flutter dependency.

- [ ] **Step 1: Write failing composer tests**

```dart
test('digits and decimal produce exact minor units', () {
  final c = ExpenseAmountComposer();
  c.pressDigit('1');
  c.pressDigit('2');
  c.pressDecimal();
  c.pressDigit('3');
  c.pressDigit('4');
  c.pressDigit('9');
  expect(c.displayText, '12.34');
  expect(c.totalMinor, 1234);
});

test('accumulate keeps exact pending total and clears current input', () {
  final c = ExpenseAmountComposer();
  c.pressDigit('5');
  c.pressDigit('0');
  expect(c.accumulate(), isTrue);
  c.pressDigit('2');
  c.pressDigit('5');
  expect(c.pendingMinor, 5000);
  expect(c.totalMinor, 7500);
  c.clearPending();
  expect(c.totalMinor, 2500);
});
```

- [ ] **Step 2: Run the unit test and verify it fails**

Run: `/Users/caojianing/flutter/bin/flutter test test/core/expense_amount_composer_test.dart`

Expected: compile FAIL because `ExpenseAmountComposer` does not exist.

- [ ] **Step 3: Implement integer-safe composition**

Parse the input by splitting whole and fractional strings; do not use `double`. Enforce one decimal separator, two fraction digits, and nine numeric digits. Initialize edit mode from `initialMinor` without thousands separators. Each mutating method calls `notifyListeners()` only when state changes.

- [ ] **Step 4: Add edge-case tests**

Cover duplicate decimal taps, backspace, leading zero, `00`, nine-digit cap, failed accumulation of zero, edit initialization, and pending reset.

- [ ] **Step 5: Run the unit test**

Run: `/Users/caojianing/flutter/bin/flutter test test/core/expense_amount_composer_test.dart`

Expected: PASS.

- [ ] **Step 6: Commit the composer**

```bash
git add lib/features/ledger/expense_amount_composer.dart test/core/expense_amount_composer_test.dart
git commit -m "feat(ledger): add exact quick-entry amount composer"
```

### Task 3: Build the semantic custom keypad

**Files:**
- Create: `lib/features/ledger/expense_keypad.dart`
- Create: `test/widget/expense_keypad_test.dart`

**Interfaces:**
- Produces: `ExpenseKeypad` with callbacks `onDigit`, `onDecimal`, `onBackspace`, `onAccumulate`, `onSave`; booleans `canAccumulate`, `canSave`, `saving`; stable keys `expense-key-0` through `expense-key-9`, `expense-key-00`, `expense-key-decimal`, `expense-key-backspace`, `expense-key-accumulate`, and `save-button`.
- Consumes: `TravelSpacing`, `TravelRadii`, `TravelMotion`, `TravelTouch`, and `AppColors`.

- [ ] **Step 1: Write a failing widget test**

```dart
testWidgets('keypad dispatches digits and exposes semantic labels',
    (tester) async {
  final pressed = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: Scaffold(body: ExpenseKeypad(
      onDigit: pressed.add,
      onDecimal: () => pressed.add('.'),
      onBackspace: () => pressed.add('backspace'),
      onAccumulate: () => pressed.add('plus'),
      onSave: () => pressed.add('save'),
      canAccumulate: true,
      canSave: true,
      saving: false,
    )),
  ));
  await tester.tap(find.byKey(const ValueKey('expense-key-4')));
  await tester.tap(find.byKey(const ValueKey('expense-key-accumulate')));
  await tester.tap(find.byKey(const ValueKey('save-button')));
  expect(pressed, ['4', 'plus', 'save']);
  expect(find.bySemanticsLabel('删除一位'), findsOneWidget);
});
```

- [ ] **Step 2: Run it and verify the missing widget failure**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/expense_keypad_test.dart`

Expected: compile FAIL because `ExpenseKeypad` does not exist.

- [ ] **Step 3: Implement the approved four-column layout**

Rows are `1 2 3 delete`, `4 5 6 plus`, `7 8 9 00`, and `. 0 save(save spans two columns)`. Use custom surfaces and `InkResponse`, 48px minimum targets, semantic button labels, disabled styling, and `HapticFeedback.selectionClick()`/`lightImpact()`.

- [ ] **Step 4: Test disabled save and loading state**

Verify `onSave` is not called when `canSave` is false and the save cell shows a progress indicator when `saving` is true.

- [ ] **Step 5: Run keypad tests and analyzer**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/expense_keypad_test.dart`

Expected: PASS.

Run: `/Users/caojianing/flutter/bin/flutter analyze`

Expected: `No issues found!`.

- [ ] **Step 6: Commit the keypad**

```bash
git add lib/features/ledger/expense_keypad.dart test/widget/expense_keypad_test.dart
git commit -m "feat(ledger): add branded expense keypad"
```

### Task 4: Extract and restyle the category selector

**Files:**
- Create: `lib/features/ledger/expense_category_picker.dart`
- Modify: `lib/features/ledger/expense_entry_page.dart`
- Modify: `test/widget/smoke_test.dart`

**Interfaces:**
- Produces: `ExpenseCategoryPicker({required int? selectedCategoryId, required ValueChanged<int> onSelected})` and preserves stable `ValueKey('cat-${category.name}')` identifiers.
- Consumes: `categoriesProvider`, `AppIcon`, foundation tokens, and category colors.

- [ ] **Step 1: Add a smoke assertion for selector behavior**

After opening entry, tap `cat-餐饮`, assert the selector renders `正餐`, and tap it to assert the selected category changes to the child category in the stored expense.

- [ ] **Step 2: Run the focused smoke test before extraction**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/smoke_test.dart --plain-name "create trip -> enter ledger -> quick entry 400 solo"`

Expected: PASS, establishing current behavior.

- [ ] **Step 3: Move `_CategoryGrid`, `_CategoryButton`, and `_SubCategoryChip` into the new file**

Replace square tinted cards with 48px rounded icon surfaces, a visible border and label-weight change for selection, and compact subcategory chips. Use 12px minimum labels and preserve all provider/filter behavior.

- [ ] **Step 4: Run focused and full smoke tests**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/smoke_test.dart`

Expected: all widget smoke tests PASS.

- [ ] **Step 5: Commit the extraction**

```bash
git add lib/features/ledger/expense_category_picker.dart lib/features/ledger/expense_entry_page.dart test/widget/smoke_test.dart
git commit -m "refactor(ledger): extract expense category picker"
```

### Task 5: Rebuild quick entry around the custom keypad

**Files:**
- Modify: `lib/features/ledger/expense_entry_page.dart`
- Modify: `test/widget/smoke_test.dart`

**Interfaces:**
- Consumes: `ExpenseAmountComposer`, `ExpenseKeypad`, `ExpenseCategoryPicker`, existing rate/split repositories, and existing `showExpenseEntryPage` signature.
- Produces: the same `Future<bool> showExpenseEntryPage(...)` behavior and repository payloads; no caller changes.

- [ ] **Step 1: Change the smoke-test amount helper to tap keypad keys**

```dart
Future<void> tapAmount(WidgetTester tester, String amount) async {
  for (final char in amount.characters) {
    final suffix = char == '.' ? 'decimal' : char;
    await tester.tap(find.byKey(ValueKey('expense-key-$suffix')));
    await tester.pump();
  }
}
```

The existing smoke tests must now fail because the current page still exposes `amount-input` instead of keypad keys.

- [ ] **Step 2: Run the primary entry smoke tests and verify failure**

Run: `/Users/caojianing/flutter/bin/flutter test test/widget/smoke_test.dart --plain-name "create trip -> enter ledger -> quick entry 400 solo"`

Expected: FAIL with no widget found for `expense-key-4`.

- [ ] **Step 3: Replace the amount `TextField` and pending state with the composer**

Initialize `ExpenseAmountComposer(initialMinor: widget.initial?.amountMinor ?? 0)`, listen with `AnimatedBuilder` or a state listener, and dispose it. Derive `_amountMinor` from `composer.totalMinor`. Remove `_AmountInputFormatter`, `_amountController`, `_pendingMinor`, `_currentMinor`, `_onAmountChanged`, and `_accumulate`.

- [ ] **Step 4: Compose the approved one-screen layout**

Build `SafeArea > Column` with branded top bar, scrollable amount/category/secondary controls, and a fixed `ExpenseKeypad`. Keep amount, four-column top categories, and save visible at 390×844. At shorter heights the middle content scrolls while the top bar and keypad remain reachable.

- [ ] **Step 5: Preserve all secondary flows**

Wire currency, split, date, note, accumulation, exchange-rate retry, edit initialization, and save payloads to existing logic. Catch repository save errors, reset `_saving`, retain the draft, and show `保存失败，请重试`.

- [ ] **Step 6: Add entry-specific assertions**

Cover accumulation (`400 + 25 = 425`), save disabled at zero, last category preselection, foreign currency rate, four-way split, edit initialization, and note preservation.

- [ ] **Step 7: Run focused and complete tests**

Run: `/Users/caojianing/flutter/bin/flutter test test/core/expense_amount_composer_test.dart test/widget/expense_keypad_test.dart test/widget/smoke_test.dart`

Expected: PASS.

Run: `/Users/caojianing/flutter/bin/flutter test`

Expected: all tests PASS.

Run: `/Users/caojianing/flutter/bin/flutter analyze`

Expected: `No issues found!`.

- [ ] **Step 8: Commit the rebuilt entry**

```bash
git add lib/features/ledger/expense_entry_page.dart test/widget/smoke_test.dart
git commit -m "feat(ledger): rebuild one-screen quick entry"
```

### Task 6: Prepare the first real-device checkpoint

**Files:**
- Modify: `README.md`
- Modify: `lib/core/changelog.dart`

**Interfaces:**
- Produces: documented debug-build command and a concise real-device checklist.
- Consumes: the completed foundation and quick-entry behavior.

- [ ] **Step 1: Update documentation**

Document that entry uses the branded custom keypad and add the device checks: one-hand reach, key repeat, decimal/delete/accumulate, haptics, split/date/note, foreign currency, dark mode, 320px-width layout, and system text scaling.

- [ ] **Step 2: Build platform artifacts without changing signing settings**

Run: `/Users/caojianing/flutter/bin/flutter build apk --debug`

Expected: debug APK is produced under `build/app/outputs/flutter-apk/`.

Run on a configured iPhone through the existing Xcode/Flutter device workflow; do not alter signing files automatically.

- [ ] **Step 3: Run final milestone verification**

Run: `/Users/caojianing/flutter/bin/flutter analyze`

Expected: `No issues found!`.

Run: `/Users/caojianing/flutter/bin/flutter test`

Expected: all tests PASS.

- [ ] **Step 4: Commit milestone documentation**

```bash
git add README.md lib/core/changelog.dart
git commit -m "docs: add quick-entry device acceptance checklist"
```
