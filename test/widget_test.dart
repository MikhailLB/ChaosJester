import 'package:flutter_test/flutter_test.dart';

import 'package:jesterchaos/main.dart';

void main() {
  testWidgets('App launches with loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ChaosJesterApp());
    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
