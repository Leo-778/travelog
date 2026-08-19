# Trip Ledger and Insights Implementation Plan

**Goal:** Turn the trip screen into one branded shell with three equal chapters—账目、洞察、报告—and rebuild the ledger and insight reading hierarchy without changing repositories or money semantics.

**Architecture:** Keep `LedgerPage` as the data-loading shell. Add a reusable controller-bound chapter switcher, move insight calculations into a deterministic core snapshot, keep the ledger lazy with slivers, and temporarily embed the existing report surface as the third chapter until the report milestone replaces it.

**Constraints:** Preserve edit/archive/CSV behavior, show every nonzero top category, merge missing categories into 未分类, use system fonts and UI tokens, retain 48px targets, and run the full suite at milestone end.

## Task 1: Add the chapter switcher

**Files:**
- Create `lib/ui/components/chapter_switcher.dart`
- Create `test/widget/chapter_switcher_test.dart`

1. Write a failing test for three semantic buttons and controller dispatch.
2. Implement `ChapterSwitcher(controller, labels)` with custom surfaces, selected semantics, reduced-motion behavior, and 48px targets.
3. Run the focused test and analyzer.
4. Commit `feat(ui): add trip chapter switcher`.

## Task 2: Build deterministic insight data

**Files:**
- Create `lib/core/insights.dart`
- Create `test/core/insights_test.dart`

1. Write failing tests for scope switching, all nonzero categories, subcategory rollup, missing-category merge, max expense, max day, daily average, and summary text.
2. Implement integer-only `buildInsightSnapshot` with no UI dependencies.
3. Run focused core tests and analyzer.
4. Commit `feat(insights): add deterministic trip insight snapshot`.

## Task 3: Rebuild the trip shell and ledger chapter

**Files:**
- Modify `lib/features/ledger/ledger_page.dart`
- Modify `lib/features/ledger/report_page.dart`
- Modify `test/widget/smoke_test.dart`

1. Change smoke expectations from 时间线/统计 plus report icon to 账目/洞察/报告.
2. Replace the two-tab AppBar shell with a branded header, compact trip summary, `ChapterSwitcher`, and three chapter views.
3. Embed the current report surface in the third chapter; keep the standalone route compatible.
4. Remove the decorative timeline rail, make date headers compact and sticky, and make ledger rows note-first with nonrepeating secondary details.
5. Keep the add action visible only in editable 账目 and keep archived trips readable.
6. Run all smoke tests and commit `feat(ledger): establish three-chapter trip shell`.

## Task 4: Rebuild the insights chapter

**Files:**
- Modify `lib/features/ledger/stats_view.dart`
- Modify `test/widget/smoke_test.dart`

1. Add smoke assertions for conclusion-first ordering, scope switching, every nonzero category, unknown-category fallback, and drilldown.
2. Replace the stock segmented control with a custom scope switch.
3. Render summary sentence first, then single-highest / highest day / daily average metrics, complete category list and trend.
4. Preserve child-category and direct-entry drilldown; avoid Top-N truncation.
5. Run focused, full, and analyzer checks.
6. Commit `feat(insights): rebuild conclusion-first insight chapter`.

## Task 5: Verify milestone

1. Run `flutter analyze`.
2. Run `flutter test`.
3. Record Android SDK / CocoaPods build-environment limitations without changing signing or installing global tooling.
