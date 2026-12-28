import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/main.dart' as app;

void main() {
  testWidgets('Unsupported platforms render guidance before Firebase starts', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await app.main();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
    await tester.pumpAndSettle();
    expect(find.text('Deschide ReWear pe Android sau iOS'), findsOneWidget);
  });
}
