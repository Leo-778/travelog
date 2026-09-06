import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/app/theme.dart';

void main() {
  testWidgets('travel theme exposes travel semantic colors in both modes', (
    tester,
  ) async {
    const cases = <(Brightness, Color)>[
      (Brightness.light, Color(0xFFFFFFFF)),
      (Brightness.dark, Color(0xFF15181D)),
    ];

    for (final (brightness, expectedPaper) in cases) {
      AppColors? colors;
      TextStyle? bodyStyle;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(brightness),
          darkTheme: buildAppTheme(brightness),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: Builder(
            builder: (context) {
              colors = appColors(context);
              bodyStyle = Theme.of(context).textTheme.bodyMedium;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(colors?.paper, expectedPaper);
      expect(bodyStyle?.fontSize, greaterThanOrEqualTo(14));
    }
  });
}
