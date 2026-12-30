import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rewear/data/history_repository.dart';
import 'package:rewear/data/wardrobe_repository.dart';
import 'package:rewear/database/database_helper.dart';
import 'package:rewear/logic/question_verification.dart';
import 'package:rewear/screens/questionnaire_screen.dart';
import 'package:rewear/theme/app_theme.dart';
import 'package:rewear/widgets/verdict_style.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  late Directory dir;
  late DatabaseHelper helper;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rewear_q_');
    await factory.setDatabasesPath(dir.path);
    helper = DatabaseHelper(factory: factory);
  });

  tearDown(() async {
    await helper.close();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  test('VerdictStyle.fromType maps all DecisionType values consistently', () {
    expect(VerdictStyle.fromType(DecisionType.buy).category, 'buy');
    expect(VerdictStyle.fromType(DecisionType.buy).shortLabel, 'Merită');
    expect(VerdictStyle.fromType(DecisionType.wait).category, 'wait');
    expect(VerdictStyle.fromType(DecisionType.wait).shortLabel, '30 zile');
    expect(VerdictStyle.fromType(DecisionType.skip).category, 'skip');
    expect(VerdictStyle.fromType(DecisionType.skip).shortLabel, 'Nu cumpăra');
  });

  testWidgets(
    'Completing all 6 favorable answers shows Buy verdict and saves to SQLite history',
    (tester) async {
      await tester.runAsync(() => helper.database);

      const candidate = Garment(
        id: 'eval-item-1',
        name: 'Trench bej',
        priceCents: 24990,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: QuestionnaireScreen(candidate: candidate, database: helper),
        ),
      );
      await tester.pumpAndSettle();

      // Favorable answers: Q1=Da, Q2=Da, Q3=Da, Q4=Nu, Q5=Da, Q6=Da
      final answers = [true, true, true, false, true, true];
      for (var i = 0; i < answers.length; i++) {
        expect(find.text(decisionQuestions[i].text), findsOneWidget);
        await tester.tap(find.text(answers[i] ? 'Da' : 'Nu'));
        await tester.pumpAndSettle();
        final nextLabel = i == answers.length - 1
            ? 'Vezi verdictul'
            : 'Continuă';
        await tester.tap(find.text(nextLabel));
        await tester.pumpAndSettle();
      }

      expect(find.text('Merită'), findsOneWidget);
      expect(find.text('Scor: 6/6'), findsOneWidget);
      expect(find.text('Ia-l! Este o achiziție bine gândită.'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Salvează în istoric'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Salvează în istoric'));
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          final entries = await HistoryRepository(helper).getAll();
          if (entries.isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();

      expect(find.text('Salvat în istoric'), findsOneWidget);

      final result = await tester.runAsync(() async {
        final savedHistory = await HistoryRepository(helper).getAll();
        final db = await helper.database;
        final savedAnswers = await db.query('evaluation_answers');
        return (savedHistory, savedAnswers);
      });
      final (savedHistory, savedAnswers) = result!;
      expect(savedHistory, hasLength(1));
      expect(savedHistory.single.item.name, 'Trench bej');
      expect(savedHistory.single.item.score, 6);
      expect(savedHistory.single.item.verdict, 'Ia-l!');
      expect(savedAnswers, hasLength(6));
    },
  );

  testWidgets(
    'Answering No to eliminatory Q6 displays eliminatory skip verdict and reasons',
    (tester) async {
      const candidate = Garment(id: 'eval-item-2', name: 'Geacă piele');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: QuestionnaireScreen(candidate: candidate, database: helper),
        ),
      );
      await tester.pumpAndSettle();

      // Q1..Q5 favorable, Q6=Nu (eliminatory!)
      final answers = [true, true, true, false, true, false];
      for (var i = 0; i < answers.length; i++) {
        await tester.tap(find.text(answers[i] ? 'Da' : 'Nu'));
        await tester.pumpAndSettle();
        final nextLabel = i == answers.length - 1
            ? 'Vezi verdictul'
            : 'Continuă';
        await tester.tap(find.text(nextLabel));
        await tester.pumpAndSettle();
      }

      expect(find.text('Nu cumpăra'), findsOneWidget);
      expect(find.text('Scor: 5/6'), findsOneWidget);
      expect(
        find.text('Nu cumpăra, nu ai bani suficienți!'),
        findsOneWidget,
      );
      expect(
        find.text('Nu îți rămân suficienți bani după achiziție.'),
        findsOneWidget,
      );
    },
  );
}
