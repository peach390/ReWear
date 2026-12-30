import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rewear/data/wardrobe_catalog.dart';
import 'package:rewear/screens/product_entry.dart';
import 'package:rewear/services/product_lookup.dart';

void main() {
  final catalog = WardrobeCatalog(
    {
      'brands': {2: 'Zara'},
      'materials': {1: 'Bumbac'},
      'colors': {7: 'Alb'},
      'subcategories': {5: 'Tricou'},
      'patterns': {},
      'fits': {},
      'styles': {},
      'seasons': {},
    },
    {5: 3},
    Directory.systemTemp,
  );

  test('QR accepts public HTTPS links or plain product references', () {
    expect(
      productLink('https://shop.example.com/item?ref=0034')?.host,
      'shop.example.com',
    );
    for (final input in [
      'javascript:evil()',
      'http://example.org',
      'https://user@shop.example',
      'https://127.0.0.1/foo',
      'https://test.local/',
      'https://test.example/ a',
    ]) {
      expect(productLink(input), isNull);
    }
    expect(productReference('0012/345/67'), '0012/345/67');
    expect(productReference('WIFI:T:WPA;P:123;'), isNull);
    expect(productSearch('H&M', '001/2').queryParameters['q'], 'H&M 001/2');
  });

  test(
    'Label fields and verified page information combine into an editable draft',
    () {
      final tag = ProductDetails.parse(
        '{"recognized":false,"size":"M","priceRon":"99,90","materials":[{"id":1,"percent":80},{"id":99,"percent":20}]}',
        catalog,
      );
      final product = ProductDetails.parse(
        '{"recognized":true,"name":"Tricou alb","subcategories":5,"colors":[7,88]}',
        catalog,
      );
      final draft = product
          .withLabel(tag)
          .draft(
            catalog,
            reference: '00123',
            brandName: 'ZARA',
            url: 'https://shop.example/item',
          );
      expect(draft.brandId, 2);
      expect(draft.materials, {1: 80});
      expect(draft.size, 'M');
      expect(draft.priceCents, 9990);
      expect(draft.colors, {7});
      expect(draft.productCode, '00123');
      expect(draft.subcategoryId, 5);
      expect(draft.productUrl, 'https://shop.example/item');
    },
  );

  testWidgets('Manual entry stays available without scanning or uploading', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProductEntry(
          title: 'Articol',
          catalog: catalog,
          form: (draft) => const Scaffold(body: Text('Formular')),
        ),
      ),
    );
    expect(find.text('Scanează codul QR'), findsOneWidget);
    expect(find.text('Fotografiază eticheta'), findsOneWidget);
    await tester.tap(find.text('Introdu manual'));
    await tester.pumpAndSettle();
    expect(find.text('Formular'), findsOneWidget);
  });
}
