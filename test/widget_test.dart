import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/main.dart';
import 'package:rewear/screens/start_screen.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  testWidgets('Validate account forms before contacting Firebase', (
    tester,
  ) async {
    await tester.pumpWidget(
      ReWearApp(accounts: Stream.value(null), signOut: () async {}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Intră în cont'));
    await tester.pump();
    expect(find.text('Introdu o adresă de email validă.'), findsOneWidget);
    await tester.tap(find.text('Nu ai cont? Înregistrează-te'));
    await tester.pumpAndSettle();
    expect(find.text('Creează cont'), findsOneWidget);
  });

  testWidgets(
    'ReWear switches local databases and returns to login on logout',
    (tester) async {
      final accounts = StreamController<String?>();
      addTearDown(accounts.close);
      await tester.pumpWidget(
        ReWearApp(
          accounts: accounts.stream,
          signOut: () async => accounts.add(null),
        ),
      );
      accounts.add('one');
      await tester.pumpAndSettle();
      final first = tester
          .widget<StartScreen>(find.byType(StartScreen))
          .database
          .filename;
      accounts.add('two');
      await tester.pumpAndSettle();
      expect(
        tester.widget<StartScreen>(find.byType(StartScreen)).database.filename,
        isNot(first),
      );
      await tester.tap(find.byTooltip('Deconectare'));
      await tester.pumpAndSettle();
      expect(find.byType(StartScreen), findsNothing);
      expect(find.text('Intră în cont'), findsOneWidget);
    },
  );
}
