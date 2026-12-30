import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:rewear/services/garment_recognition.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rewear/data/wardrobe_catalog.dart';
import 'package:rewear/data/wardrobe_repository.dart';
import 'package:rewear/screens/garment_form.dart';
import 'package:rewear/theme/app_theme.dart';

class _Repository implements WardrobeRepository {
  Garment? saved;
  String? removed;
  @override
  Future<void> save(Garment item, {bool addToWardrobe = false}) async {
    if (addToWardrobe) saved = item;
  }

  @override
  Future<void> removeFromWardrobe(String id) async {
    removed = id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final catalog = WardrobeCatalog(
    {
      'categories': {1: 'Topuri'},
      'subcategories': {2: 'Tricou'},
      'materials': {1: 'Bumbac'},
      for (final k in [
        'brands',
        'fits',
        'patterns',
        'styles',
        'colors',
        'occasions',
        'seasons',
      ])
        k: {},
    },
    {2: 1},
    Directory.systemTemp,
  );

  Future<void> open(
    WidgetTester tester,
    _Repository repo, [
    Garment? item,
  ]) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: GarmentForm(catalog: catalog, repository: repo, item: item),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.pumpAndSettle();
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('Save without photo, select type and parse RON', (tester) async {
    final repo = _Repository();
    await open(tester, repo);
    await tester.enterText(find.byType(TextFormField).first, 'Tricou alb');
    await tap(tester, 'Categorie *');
    await tap(tester, 'Topuri');
    await tap(tester, 'Subcategorie *');
    await tap(tester, 'Tricou');
    await tester.enterText(find.byType(TextFormField).at(2), '49,90');
    await tap(tester, 'Salvează');
    expect(repo.saved?.subcategoryId, 2);
    expect(repo.saved?.priceCents, 4990);
    expect(repo.saved?.images, isEmpty);
  });
  const item = Garment(
    id: 'a',
    name: 'Alb',
    subcategoryId: 2,
    materials: {1: 100},
    productCode: 'SKU',
  );
  testWidgets('Edit preserves IDs and material values', (tester) async {
    final repo = _Repository();
    await open(tester, repo, item);
    await tester.enterText(find.byType(TextFormField).first, 'Editat');
    await tap(tester, 'Salvează');
    expect(repo.saved?.id, 'a');
    expect(repo.saved?.name, 'Editat');
    expect(repo.saved?.materials, item.materials);
    expect(repo.saved?.productCode, 'SKU');
  });
  testWidgets('Removal requires confirmation', (tester) async {
    final repo = _Repository();
    await open(tester, repo, item);
    await tap(tester, 'Elimină din garderobă');
    expect(repo.removed, isNull);
    await tap(tester, 'Elimină');
    expect(repo.removed, 'a');
  });

  test('Filter unknown IDs and infer the parent category', () {
    final parsed = parseGarment(
      '{"recognized":true,"subcategories":2,"colors":[98],"patterns":99,"name":"Tricou"}',
      catalog,
    )!;
    expect(parsed.single, {'categories': 1, 'subcategories': 2});
    expect(parsed.multi['colors'], isEmpty);
    expect(parseGarment('{"recognized":false}', catalog), isNull);
  });
  testWidgets('Only send after opt-in and protect user input while waiting', (
    tester,
  ) async {
    final reply = Completer<GarmentSuggestion?>();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: GarmentForm(
          catalog: catalog,
          repository: _Repository(),
          pickPhoto: (_) async =>
              XFile.fromData(Uint8List(4), path: 'test-photo.jpg'),
          recognize: (bytes, c) {
            calls++;
            return reply.future;
          },
        ),
      ),
    );
    await tap(tester, 'Galerie');
    expect(calls, 0);
    await tester.tap(find.text('Activează'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
    await tester.enterText(find.byType(TextFormField).first, 'Preferatul meu');
    reply.complete(
      GarmentSuggestion('Tricou alb', {
        'categories': 1,
        'subcategories': 2,
      }, {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Preferatul meu'), findsOneWidget);
    expect(find.text('Tricou'), findsOneWidget);
  });

  testWidgets('Evaluation uses the draft without saving it', (tester) async {
    final repo = _Repository();
    Garment? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: GarmentForm(
          catalog: catalog,
          repository: repo,
          onEvaluate: (value) async {
            draft = value;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'Nou');
    await tap(tester, 'Categorie *');
    await tap(tester, 'Topuri');
    await tap(tester, 'Subcategorie *');
    await tap(tester, 'Tricou');
    await tap(tester, 'Compară cu garderoba');
    expect(draft?.subcategoryId, 2);
    expect(repo.saved, isNull);
  });
}
