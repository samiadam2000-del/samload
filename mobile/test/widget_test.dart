import 'package:flutter_test/flutter_test.dart';

import 'package:samload_mobile/main.dart';

void main() {
  testWidgets('SamLoadApp renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SamLoadApp(autoInitialize: false));
    await tester.pump();
    expect(find.text('SamLoad'), findsOneWidget);
  });
}
