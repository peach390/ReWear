import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;

import 'product_lookup.dart';

class StoreFailure implements Exception {
  final String message;
  const StoreFailure(this.message);
}

class StorePage {
  final ProductDetails details;
  final Uri? image;
  final Uri source;
  const StorePage(this.details, this.image, this.source);
}

Iterable<Map> _products(dynamic node, [int depth = 0]) sync* {
  if (depth > 10) return;
  if (node is List) {
    for (final child in node) {
      yield* _products(child, depth + 1);
    }
  } else if (node is Map) {
    final type = node['@type'];
    if (type == 'Product' ||
        type == 'ProductGroup' ||
        (type is List && type.contains('Product'))) {
      yield node;
    } else {
      for (final key in ['@graph', 'mainEntity']) {
        yield* _products(node[key], depth + 1);
      }
    }
  }
}

StorePage parseStorePage(String body, Uri source) {
  final doc = html.parse(body);
  String text(dynamic value) =>
      value is String ? value.trim().replaceAll(RegExp(r'\s+'), ' ') : '';
  String meta(String key) => text(
    doc
        .querySelector('meta[property="$key"],meta[name="$key"]')
        ?.attributes['content'],
  );
  final products = <Map>[];
  for (final script in doc.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    try {
      products.addAll(_products(jsonDecode(script.text)));
    } on FormatException {
      continue;
    }
  }
  final product = products.firstWhere(
    (p) => text(p['name']).isNotEmpty,
    orElse: () => {},
  );
  var title = text(product['name']);
  if (title.isEmpty) title = meta('og:title');
  if (title.isEmpty) title = text(doc.querySelector('h1')?.text);
  if (title.isEmpty) title = text(doc.querySelector('title')?.text);
  final picture = product['image'];
  final first = picture is List ? picture.firstOrNull : picture;
  var src = text(first is Map ? first['contentUrl'] ?? first['url'] : first);
  if (src.isEmpty) src = meta('og:image');
  if (src.isEmpty) src = meta('twitter:image');
  if (title.isEmpty ||
      title.length > 180 ||
      RegExp(
        'access denied|just a moment|captcha|page not found|robot check|forbidden|attention required|404 not found',
        caseSensitive: false,
      ).hasMatch(title)) {
    throw const StoreFailure(
      'Magazinul nu a furnizat o denumire de produs utilizabilă.',
    );
  }
  if (product.isEmpty &&
      !meta('og:type').contains('product') &&
      (src.isEmpty || source.path == '/' || source.path.isEmpty)) {
    throw const StoreFailure(
      'Pagina s-a deschis, dar nu conține informații publice despre produs.',
    );
  }
  final brand = product['brand'];
  final ref = product['sku'];
  final uri = Uri.tryParse(src);
  return StorePage(
    ProductDetails(
      name: title,
      brand: text(brand is Map ? brand['name'] : brand),
      code: ref is int ? ref.toString() : text(ref),
    ),
    src.isEmpty || uri == null
        ? null
        : productLink(source.resolveUri(uri).toString()),
    source,
  );
}

// A QR or CDN redirect must not lead to a device on the local network.
bool publicAddress(InternetAddress address) {
  final b = address.rawAddress;
  if (b.length == 16) {
    return b[0] & 0xe0 == 0x20 &&
        !(b[0] == 0x20 &&
            (b[1] == 2 || b[1] == 1 && b[2] == 0x0d && b[3] == 0xb8));
  }
  return ![0, 10, 127].contains(b[0]) &&
      b[0] < 224 &&
      !(b[0] == 169 && b[1] == 254) &&
      !(b[0] == 172 && b[1] >= 16 && b[1] <= 31) &&
      !(b[0] == 192 && [0, 168].contains(b[1])) &&
      !(b[0] == 100 && b[1] >= 64 && b[1] <= 127) &&
      !(b[0] == 198 && [18, 19].contains(b[1]));
}

Future<ConnectionTask<Socket>> _connect(
  Uri uri,
  String? proxy,
  int? port,
) async {
  if (proxy != null || productLink(uri.toString()) == null) {
    throw const StoreFailure('Adresă neacceptată.');
  }
  final addresses = await InternetAddress.lookup(uri.host);
  final ip = addresses.where(publicAddress).firstOrNull;
  if (ip == null) throw const StoreFailure('Adresa nu este publică.');
  final task = await Socket.startConnect(ip, 443);
  final secure = task.socket.then(
    (socket) => SecureSocket.secure(socket, host: uri.host),
  );
  return ConnectionTask.fromSocket(secure, task.cancel);
}

Future<(Uri, Uint8List)> _fetch(Uri input, {required bool image}) async {
  final client = HttpClient()
    ..connectionFactory = _connect
    ..connectionTimeout = const Duration(seconds: 7);
  Future<(Uri, Uint8List)> download() async {
    var uri = input;
    for (var i = 0; i < 6; i++) {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(
        'Accept',
        image
            ? 'image/jpeg,image/png,image/webp'
            : 'text/html,application/xhtml+xml',
      );
      final response = await request.close();
      final location = response.headers.value('location');
      if (response.isRedirect && location != null) {
        final next = productLink(uri.resolve(location).toString());
        if (next == null) {
          throw const StoreFailure(
            'Redirecționare către o adresă neacceptată.',
          );
        }
        await response.listen(null).cancel();
        uri = next;
        continue;
      }
      if (response.statusCode != 200) {
        throw StoreFailure(
          'Magazinul a răspuns cu HTTP ${response.statusCode}.',
        );
      }
      final mime = response.headers.contentType?.mimeType;
      if (!(image
              ? ['image/jpeg', 'image/webp', 'image/png']
              : ['text/html', 'application/xhtml+xml'])
          .contains(mime)) {
        throw const StoreFailure('Formatul primit nu poate fi citit.');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (bytes.length + chunk.length > (image ? 8000000 : 5000000)) {
          throw const StoreFailure('Fișierul este prea mare pentru import.');
        }
        bytes.add(chunk);
      }
      return (uri, bytes.takeBytes());
    }
    throw const StoreFailure('Prea multe redirecționări.');
  }

  try {
    return await download().timeout(const Duration(seconds: 14));
  } finally {
    client.close(force: true);
  }
}

Future<StorePage> loadStorePage(Uri uri) async {
  final (source, bytes) = await _fetch(uri, image: false);
  return parseStorePage(utf8.decode(bytes, allowMalformed: true), source);
}

Future<Uint8List> loadStorePhoto(Uri uri) async =>
    (await _fetch(uri, image: true)).$2;

Future<StorePage> identifyPage(
  Uri url, {
  Future<StorePage> Function(Uri) fetch = loadStorePage,
  Future<String?> Function(Uri) title = readProductName,
}) async {
  String reason;
  try {
    return await fetch(url);
  } on StoreFailure catch (e) {
    reason = e.message;
  } on TimeoutException {
    reason = 'Magazinul nu a răspuns la timp.';
  } on IOException {
    reason = 'Nu am putut deschide pagina magazinului.';
  } on FormatException {
    reason = 'Nu am putut citi datele din pagină.';
  }
  try {
    final name = await title(url).timeout(const Duration(seconds: 30));
    if (name != null) return StorePage(ProductDetails(name: name), null, url);
  } on TimeoutException {
    throw StoreFailure('$reason Analiza linkului a expirat.');
  } catch (_) {
    throw StoreFailure('$reason Serviciul AI nu a putut procesa linkul.');
  }
  throw StoreFailure('$reason Gemini nu a confirmat denumirea produsului.');
}
