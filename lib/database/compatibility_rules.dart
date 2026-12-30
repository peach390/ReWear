import 'package:sqflite/sqflite.dart';

// Starter preferences, not probabilities. Only store each unordered pair once.
Future<void> seedCompatibility(Database db) async {
  final batch = db.batch();
  void pairs(
    String table,
    List<Map<String, Object?>> rows,
    int Function(String, String) score,
  ) {
    for (final a in rows) {
      for (final b in rows) {
        final first = a['id'] as int, second = b['id'] as int;
        if (first > second) continue;
        batch.insert('${table}_compatibility', {
          'first_id': first,
          'second_id': second,
          'score': score(a['label'] as String, b['label'] as String),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
  }

  pairs(
    'subcategory',
    await db.rawQuery("""
    SELECT s.id, CASE
      WHEN s.name IN ('Hanorac','Bustieră') THEN 'Topuri'
      WHEN s.name='Pantaloni sport' THEN 'Pantaloni'
      WHEN s.name='Trening' THEN 'Rochii și salopete'
      ELSE c.name END AS label
    FROM subcategories s JOIN categories c ON c.id=s.category_id
  """),
    (a, b) {
      if (a == b) return 0;
      final types = {a, b};
      if (types.contains('Accesorii') || types.contains('Genți')) return 85;
      if (types.contains('Încălțăminte') ||
          types.contains('Îmbrăcăminte exterioară')) {
        return 95;
      }
      if (types.contains('Rochii și salopete')) {
        return types.contains('Tricotaje') ? 75 : 0;
      }
      if (types.containsAll(['Topuri', 'Tricotaje'])) return 75;
      if (types.containsAll(['Pantaloni', 'Fuste'])) return 0;
      return 100;
    },
  );

  pairs(
    'color',
    await db.rawQuery('SELECT id, COALESCE(family,name) AS label FROM colors'),
    (a, b) {
      const neutrals = {'Alb', 'Negru', 'Gri', 'Bej'};
      if (neutrals.contains(a) || neutrals.contains(b)) return 100;
      if (a == b) return 90;
      final colors = {a, b};
      if (colors.containsAll(['Maro', 'Verde']) ||
          colors.containsAll(['Albastru', 'Maro']) ||
          colors.containsAll(['Roz', 'Mov'])) {
        return 90;
      }
      return 60;
    },
  );

  pairs('style', await db.rawQuery('SELECT id,name AS label FROM styles'), (
    a,
    b,
  ) {
    if (a == b) return 100;
    for (final group in const [
      {'Sport', 'Streetwear', 'Casual'},
      {'Casual', 'Smart casual', 'Minimalist', 'Clasic'},
      {'Smart casual', 'Business', 'Elegant', 'Clasic'},
      {'Romantic', 'Vintage', 'Boho'},
      {'Glam', 'Elegant', 'Romantic'},
    ]) {
      if (group.containsAll([a, b])) return 85;
    }
    return 45;
  });
  await batch.commit(noResult: true);
}
