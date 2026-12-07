
import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/main.dart';
import 'package:rewear/screens/start_screen.dart';

void main() {
  testWidgets('ReWear displays the start screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ReWearApp());

    expect(find.byType(StartScreen), findsOneWidget);
  });
}
