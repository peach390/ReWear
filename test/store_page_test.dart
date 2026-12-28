import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/services/store_page.dart';
import 'package:rewear/services/product_lookup.dart';
import 'package:rewear/services/garment_recognition.dart';

void main() {
  final link = Uri.parse(
    'https://www.stradivarius.com/ro/top-bustiera-jacquard-l06126363?colorId=430&xs=13&pelement=532659886',
  );
  const title = 'Top bustieră jacquard';
  test('Tracking and ordering can change, product variants cannot', () {
    final reordered = link.replace(
      query: 'xs=13&pelement=532659886&utm_source=qr&colorId=430',
    );
    expect(sameProductPage(link, reordered), isTrue);
    expect(
      sameProductPage(
        link,
        link.replace(
          queryParameters: {...link.queryParameters, 'colorId': '431'},
        ),
      ),
      isFalse,
    );
    expect(sameProductPage(link, link.replace(host: 'example.com')), isFalse);
  });
  test(
    'A blocked direct request can still yield a title without an image',
    () async {
      final result = await identifyPage(
        link,
        fetch: (_) async => throw const StoreFailure('HTTP 403'),
        title: (uri) async {
          expect(uri, link);
          return title;
        },
      );
      expect(result.details.name, title);
      expect(result.image, isNull);
      await expectLater(
        identifyPage(
          link,
          fetch: (_) async => throw const StoreFailure('HTTP 403'),
          title: (_) async => null,
        ),
        throwsA(
          isA<StoreFailure>().having(
            (e) => e.message,
            'reason',
            contains('403'),
          ),
        ),
      );
    },
  );
  test(
    'Structured product and relative image are extracted without AI',
    () async {
      final page = await identifyPage(
        link,
        fetch: (uri) async => parseStorePage(
          '''
      <script type="application/ld+json">broken</script>
      <script type="application/ld+json">{"@graph":[{"@type":"Product","name":"Top bustieră jacquard","image":[{"url":"/top.jpg"}],"sku":"001"}]}</script>''',
          uri,
        ),
        title: (_) async => fail('Unexpected Gemini request'),
      );
      expect(page.details.name, title);
      expect(page.details.code, '001');
      expect(page.image, link.resolve('/top.jpg'));
    },
  );
  test('Open Graph supports title only and rejects block pages', () {
    expect(
      parseStorePage(
        '<meta property="og:type" content="product"><meta property="og:title" content="Top">',
        link,
      ).details.name,
      'Top',
    );
    expect(
      () => parseStorePage(
        '<title>Access Denied</title><meta property="og:image" content="/logo.jpg">',
        link,
      ),
      throwsA(isA<StoreFailure>()),
    );
  });
  test('Photo analysis preserves store title and tag data', () {
    final item = const ProductDetails(name: title)
        .withLabel(
          const ProductDetails(
            price: '99',
            size: 'M',
            code: '001',
            materials: {1: 80},
          ),
        )
        .withPhoto(
          GarmentSuggestion(
            'Top',
            {'subcategories': 5},
            {
              'colors': {2},
            },
          ),
        );
    expect(item.name, title);
    expect(item.code, '001');
    expect(item.price, '99');
    expect(item.size, 'M');
    expect(item.materials, {1: 80});
    expect(item.garment!.multi['colors'], {2});
    expect(item.garment!.single['subcategories'], 5);
  });
  test('Non-public destinations are rejected', () {
    for (final ip in [
      '127.0.0.1',
      '10.1.1.1',
      '169.254.169.254',
      '::1',
      '::ffff:127.0.0.1',
      'fc00::1',
    ]) {
      expect(publicAddress(InternetAddress(ip)), isFalse);
    }
  });
}
