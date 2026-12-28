import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database_helper.dart';

String newId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class WardrobeCatalog {
  final Map<String, Map<int, String>> labels;
  final Map<int, int> parents;
  final Directory folder;
  WardrobeCatalog(this.labels, this.parents, this.folder);

  File photo(String name) => File(p.join(folder.path, p.basename(name)));

  static Future<WardrobeCatalog> load(DatabaseHelper helper) async {
    final db = await helper.database;
    final labels = <String, Map<int, String>>{};
    final parents = <int, int>{};
    for (final table in [
      'categories',
      'subcategories',
      'brands',
      'colors',
      'materials',
      'patterns',
      'styles',
      'fits',
      'seasons',
      'occasions',
    ]) {
      final rows = await db.query(table, orderBy: 'name COLLATE NOCASE');
      labels[table] = {
        for (final row in rows) row['id'] as int: row['name'] as String,
      };
      if (table == 'subcategories') {
        for (final row in rows) {
          parents[row['id'] as int] = row['category_id'] as int;
        }
      }
    }
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(root.path, 'wardrobe', helper.filename));
    return WardrobeCatalog(labels, parents, folder);
  }
}
