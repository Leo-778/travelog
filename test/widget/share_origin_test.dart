import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/shared/share_origin.dart';

void main() {
  testWidgets('share origin is non-zero and inside the app view', (
    tester,
  ) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    final origin = sharePositionOriginFor(pageContext);
    final viewSize = tester.view.physicalSize / tester.view.devicePixelRatio;

    expect(origin.width, greaterThan(0));
    expect(origin.height, greaterThan(0));
    final viewRect = Offset.zero & viewSize;
    expect(origin.left, greaterThanOrEqualTo(viewRect.left));
    expect(origin.top, greaterThanOrEqualTo(viewRect.top));
    expect(origin.right, lessThanOrEqualTo(viewRect.right));
    expect(origin.bottom, lessThanOrEqualTo(viewRect.bottom));
  });
}
