// Smoke test: the app starts in demo mode (Firebase not configured)
// and shows the role selection screen in Arabic.
import 'package:flutter_test/flutter_test.dart';

import 'package:syria_taxi/main.dart';

void main() {
  testWidgets('Role selection screen shows in demo mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SyriaTaxiApp(firebaseReady: false));
    await tester.pump();

    expect(find.text('أنا راكب'), findsOneWidget);
    expect(find.text('أنا سائق تاكسي'), findsOneWidget);
    expect(find.text('المشرف'), findsOneWidget);
    expect(find.text('وضع تجريبي — Firebase غير مربوط بعد'), findsOneWidget);
  });
}
