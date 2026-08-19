import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/app/theme.dart';
import 'package:travelog/ui/components/chapter_switcher.dart';

void main() {
  testWidgets('chapter switcher exposes three equal semantic chapters', (
    tester,
  ) async {
    late TabController controller;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: DefaultTabController(
          length: 3,
          child: Builder(
            builder: (context) {
              controller = DefaultTabController.of(context);
              return Scaffold(
                body: ChapterSwitcher(
                  controller: controller,
                  labels: const ['账目', '洞察', '报告'],
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('账目，当前章节'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chapter-洞察')));
    await tester.pumpAndSettle();

    expect(controller.index, 1);
    expect(find.bySemanticsLabel('洞察，当前章节'), findsOneWidget);
    for (final label in ['账目', '洞察', '报告']) {
      final size = tester.getSize(find.byKey(ValueKey('chapter-$label')));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });
}
