// Basic smoke test for the pregnancy calendar app.

import 'package:flutter_test/flutter_test.dart';

import 'package:kalendar_kehamilan/main.dart';

void main() {
  testWidgets('renders the pregnancy calendar', (WidgetTester tester) async {
    await tester.pumpWidget(const KalendarKehamilanApp());
    await tester.pump();

    // Core sections of the result card should be present.
    expect(find.text('Kalendar Kehamilan'), findsWidgets);
    expect(find.text('Target Pencapaian'), findsOneWidget);
    expect(find.text('Hari Perkiraan Lahir'), findsOneWidget);
  });
}
