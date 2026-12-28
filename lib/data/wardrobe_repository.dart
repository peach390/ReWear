import '../database/sync_queue.dart';

import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

class Garment {
  final String id, name, currency;
  final int? subcategoryId, brandId, patternId, fitId, priceCents;
  final String? size, productUrl, productCode, newBrand;
  final Set<int> colors, styles, seasons, occasions;
  final Map<int, double?> materials;
  final List<String> images;

  const Garment({
    required this.id,
    required this.name,
    this.currency = 'RON',
    this.subcategoryId,
    this.brandId,
    this.newBrand,
    this.patternId,
    this.fitId,
    this.priceCents,
    this.size,
    this.productUrl,
    this.productCode,
    this.colors = const {},
    this.styles = const {},
    this.seasons = const {},
    this.occasions = const {},
    this.materials = const {},
    this.images = const [],
  });
}

class WardrobeRepository {
  final DatabaseHelper helper;
  WardrobeRepository(this.helper);

  // Replace the full set of attributes, preserving ownership and evaluations.
  Future<void> save(Garment item, {bool addToWardrobe = false}) async {
    final db = await helper.database;
    await db.transaction((txn) async {
      int? brandId = item.brandId;
      final brand = item.newBrand?.trim();
      if (brandId == null && brand != null && brand.isNotEmpty) {
        final rows = await txn.query(
          'brands',
          columns: ['id'],
          where: 'name=? COLLATE NOCASE',
          whereArgs: [brand],
          limit: 1,
        );
        brandId = rows.isEmpty
            ? await txn.insert('brands', {'name': brand})
            : rows.first['id'] as int;
      }
      final values = {
        'name': item.name,
        'currency': item.currency,
        'subcategory_id': item.subcategoryId,
        'brand_id': brandId,
        'pattern_id': item.patternId,
        'fit_id': item.fitId,
        'price_cents': item.priceCents,
        'size': item.size,
        'product_url': item.productUrl,
        'product_code': item.productCode,
      };
      if (await txn.update(
            'clothing_items',
            values,
            where: 'id=?',
            whereArgs: [item.id],
          ) ==
          0) {
        await txn.insert('clothing_items', {'id': item.id, ...values});
      }
      final batch = txn.batch();
      void replace(String table, Iterable<Map<String, Object?>> rows) {
        batch.delete(table, where: 'item_id=?', whereArgs: [item.id]);
        for (final row in rows) {
          batch.insert(table, {'item_id': item.id, ...row});
        }
      }

      replace('item_colors', item.colors.map((id) => {'color_id': id}));
      replace('item_styles', item.styles.map((id) => {'style_id': id}));
      replace(
        'item_occasions',
        item.occasions.map((id) => {'occasion_id': id}),
      );
      replace('item_seasons', item.seasons.map((id) => {'season_id': id}));
      replace(
        'item_materials',
        item.materials.entries.map(
          (e) => {'material_id': e.key, 'percentage': e.value},
        ),
      );
      replace(
        'item_images',
        item.images.indexed.map((e) => {'position': e.$1, 'path': e.$2}),
      );
      if (addToWardrobe) {
        batch.insert('wardrobe_items', {
          'item_id': item.id,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
      await recordChange(txn, SyncEntity.garment, item.id);
    });
  }

  Future<void> removeFromWardrobe(String id) async {
    final db = await helper.database;
    await db.transaction((txn) async {
      final count = await txn.delete(
        'wardrobe_items',
        where: 'item_id=?',
        whereArgs: [id],
      );
      if (count > 0) await recordChange(txn, SyncEntity.garment, id);
    });
  }

  Future<List<Garment>> getAll() async {
    final db = await helper.database;
    return db.transaction((txn) async {
      final items = await txn.rawQuery(
        'SELECT i.* FROM clothing_items i JOIN wardrobe_items w ON w.item_id=i.id ORDER BY w.added_at DESC,i.id',
      );
      final attributes = <String, Map<String, List<Map<String, Object?>>>>{};
      for (final table in [
        'colors',
        'styles',
        'seasons',
        'occasions',
        'materials',
        'images',
      ]) {
        final rows = await txn.rawQuery(
          'SELECT a.* FROM item_$table a JOIN wardrobe_items w USING(item_id) ${table == 'images' ? 'ORDER BY position' : ''}',
        );
        for (final row in rows) {
          final group = attributes.putIfAbsent(
            row['item_id'] as String,
            () => {},
          );
          group.putIfAbsent(table, () => []).add(row);
        }
      }
      return items.map((row) {
        final id = row['id'] as String;
        final fields = attributes[id];
        Set<int> ids(String key) => {
          for (final attr
              in fields?['${key}s'] ?? const <Map<String, Object?>>[])
            attr['${key}_id'] as int,
        };
        return Garment(
          id: id,
          name: row['name'] as String,
          currency: row['currency'] as String,
          subcategoryId: row['subcategory_id'] as int?,
          brandId: row['brand_id'] as int?,
          patternId: row['pattern_id'] as int?,
          fitId: row['fit_id'] as int?,
          priceCents: row['price_cents'] as int?,
          size: row['size'] as String?,
          productUrl: row['product_url'] as String?,
          productCode: row['product_code'] as String?,
          colors: ids('color'),
          styles: ids('style'),
          seasons: ids('season'),
          occasions: ids('occasion'),
          materials: {
            for (final attr
                in fields?['materials'] ?? const <Map<String, Object?>>[])
              attr['material_id'] as int: (attr['percentage'] as num?)
                  ?.toDouble(),
          },
          images: [
            for (final attr
                in fields?['images'] ?? const <Map<String, Object?>>[])
              attr['path'] as String,
          ],
        );
      }).toList();
    });
  }
}
