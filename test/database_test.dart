import 'package:rewear/services/wardrobe_analysis.dart';
import 'package:rewear/database/sync_queue.dart';
import 'package:rewear/database/schema_v3.dart';
import 'package:rewear/data/wardrobe_repository.dart';
import 'package:rewear/data/history_repository.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  late Directory dir;
  late DatabaseHelper helper;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rewear_');
    await factory.setDatabasesPath(dir.path);
    helper = DatabaseHelper(factory: factory);
  });
  tearDown(() async {
    await helper.close();
    await dir.delete(recursive: true);
  });

  for (final version in [1, 2, 3, 4]) {
    test('Upgrade v$version preserves catalog IDs', () async {
      final old = await factory.openDatabase(
        '${dir.path}/rewear.db',
        options: OpenDatabaseOptions(
          version: version,
          onCreate: (db, v) async {
            await db.execute(
              'CREATE TABLE categories(id INTEGER PRIMARY KEY,name TEXT NOT NULL UNIQUE)',
            );
            await db.insert('categories', {'id': 42, 'name': 'Topuri'});
            if (v >= 2) {
              await db.execute(
                'CREATE TABLE subcategories(id INTEGER PRIMARY KEY, category_id INTEGER NOT NULL REFERENCES categories(id),name TEXT NOT NULL,UNIQUE(category_id,name))',
              );
              for (final table in [
                'colors',
                'materials',
                'styles',
                'seasons',
              ]) {
                await db.execute(
                  'CREATE TABLE $table(id INTEGER PRIMARY KEY,name TEXT NOT NULL UNIQUE)',
                );
              }
              await db.insert('colors', {'id': 85, 'name': 'Bej'});
            }
            if (v >= 3) {
              await createVersion3(db);
              await db.insert('clothing_items', {
                'id': 'legacy',
                'name': 'Blugi',
              });
              await db.insert('evaluations', {
                'item_id': 'legacy',
                'verdict': 'buy',
                'questionnaire_score': 6,
                'evaluated_at': '2026-01-01',
              });
              if (v == 4) {
                await createVersion4(db);
                await db.insert('wardrobe_items', {'item_id': 'legacy'});
              }
            }
          },
        ),
      );
      await old.close();
      final db = await helper.database;
      expect(
        (await db.query(
          'subcategories',
          where: "name='Tricou'",
        )).single['category_id'],
        42,
      );
      if (version == 2) {
        expect(
          (await db.query('colors', where: "name='Bej'")).single['id'],
          85,
        );
      }
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await db.getVersion(), 5);
      if (version == 4) {
        expect((await WardrobeRepository(helper).getAll()).single.id, 'legacy');
        expect((await HistoryRepository(helper).getAll()).single.item.score, 6);
      }
      if (version >= 3) {
        final changes = await SyncQueue(db).pending();
        expect(
          changes.map((c) => c.entity),
          unorderedEquals(SyncEntity.values),
        );
        expect(changes.map((c) => c.localId), contains('legacy'));
      }
    });
  }
  test('Account databases are isolated and persist after reopen', () async {
    final a = DatabaseHelper(uid: 'A', factory: factory);
    final b = DatabaseHelper(uid: 'a', factory: factory);
    try {
      await (await a.database).insert('clothing_items', {
        'id': 'x',
        'name': 'Test',
      });
      await a.close();
      expect(await (await b.database).query('clothing_items'), isEmpty);
      expect(await (await a.database).query('clothing_items'), hasLength(1));
    } finally {
      await a.close();
      await b.close();
    }
  });
  test('Material limits, foreign keys and scores', () async {
    final db = await helper.database;
    await expectLater(
      db.insert('wardrobe_items', {'item_id': 'x'}),
      throwsA(isA<DatabaseException>()),
    );
    await db.insert('clothing_items', {'id': 'x', 'name': 'Test'});
    Future<int> material(int id, int percent) => db.insert('item_materials', {
      'item_id': 'x',
      'material_id': id,
      'percentage': percent,
    });
    await material(1, 80);
    await expectLater(material(2, 21), throwsA(isA<DatabaseException>()));
    await material(2, 20);
    await expectLater(
      db.update('item_materials', {'percentage': 90}),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      db.insert('evaluations', {
        'item_id': 'x',
        'evaluated_at': '2026',
        'questionnaire_score': 7,
        'verdict': 'buy',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.delete('clothing_items');
    expect(await db.query('item_materials'), isEmpty);
  });

  test(
    'Wardrobe edits are atomic and history deletes a single evaluation',
    () async {
      final wardrobe = WardrobeRepository(helper);
      final history = HistoryRepository(helper);
      await wardrobe.save(
        const Garment(
          id: 'x',
          name: 'Pulover',
          colors: {1, 2},
          materials: {1: 80, 2: 20},
          images: ['a', 'b'],
          priceCents: 1234,
        ),
        addToWardrobe: true,
      );
      await wardrobe.save(const Garment(id: 'y', name: 'Test'));
      final first = await history.save(
        itemId: 'x',
        verdict: Verdict.buy,
        score: 6,
      );
      await history.save(itemId: 'x', verdict: Verdict.wait, score: 4);
      await expectLater(
        wardrobe.save(const Garment(id: 'x', name: 'Invalid', colors: {-1})),
        throwsA(isA<DatabaseException>()),
      );
      final item = (await wardrobe.getAll()).single;
      expect(item.colors, {1, 2});
      expect(item.materials, {1: 80, 2: 20});
      expect(item.images, ['a', 'b']);
      await history.delete(first);
      final saved = (await history.getAll()).single.item;
      expect(saved.name, 'Pulover');
      expect(saved.price, 12.34);
      expect(saved.score, 4);
      await wardrobe.save(const Garment(id: 'x', name: 'Editat', colors: {2}));
      expect((await wardrobe.getAll()).single.colors, {2});
      await wardrobe.removeFromWardrobe('x');
      expect(await wardrobe.getAll(), isEmpty);
      expect(await history.getAll(), hasLength(1));
    },
  );

  test(
    'Offline changes survive restarts, stale acknowledgements and deletes',
    () async {
      final wardrobe = WardrobeRepository(helper);
      final history = HistoryRepository(helper);
      await wardrobe.save(
        const Garment(id: '1', name: 'Test'),
        addToWardrobe: true,
      );
      final original = (await SyncQueue(
        await helper.database,
      ).pending()).single;
      await wardrobe.removeFromWardrobe('1');
      await helper.close();
      final queue = SyncQueue(await helper.database);
      expect(await queue.acknowledge(original), isFalse);
      final latest = (await queue.pending()).single;
      expect(latest.documentId, original.documentId);
      expect(latest.deleted, isFalse);
      expect(await queue.acknowledge(latest), isTrue);
      final id = await history.save(
        itemId: '1',
        verdict: Verdict.buy,
        score: 6,
      );
      final evaluation = (await queue.pending()).single;
      expect(evaluation.documentId, isNot(original.documentId));
      await history.delete(id);
      final deletion = (await queue.pending()).single;
      expect(deletion.deleted, isTrue);
      expect(deletion.documentId, evaluation.documentId);
      expect(await queue.acknowledge(evaluation), isFalse);
      expect(await queue.acknowledge(deletion), isTrue);
      expect(await queue.pending(), isEmpty);
    },
  );

  test(
    'Comparison ranks duplicates, complementary types and incomplete data',
    () async {
      final db = await helper.database;
      Future<int> id(String table, String name) async =>
          (await db.query(
                table,
                where: 'name=?',
                whereArgs: [name],
              )).single['id']
              as int;
      final sweater = await id('subcategories', 'Pulover');
      final jeans = await id('subcategories', 'Blugi');
      final blue = await id('colors', 'Albastru');
      final light = await id('colors', 'Bleu');
      final white = await id('colors', 'Alb');
      final engine = await WardrobeAnalysis.load(db);
      Garment make(String key, int type, int? color) =>
          Garment(id: key, name: key, subcategoryId: type, colors: {?color});
      final candidate = make('a', sweater, blue);
      final pair = make('b', jeans, white);
      final result = engine.compare(candidate, [
        candidate,
        make('c', sweater, light),
        make('d', sweater, blue),
        pair,
        make('e', sweater, null),
      ]);
      expect(result.similar.map((m) => m.item.id), ['d', 'c']);
      expect(result.similar.map((m) => m.score), [100, 91]);
      expect(result.similar.first.coverage, 55);
      expect(result.compatible.single.item.id, 'b');
      expect(result.compatible.single.score, 100);
      expect(result.missingDetails, 1);
      expect(engine.compare(pair, [candidate]).compatible.single.score, 100);
      expect(engine.compare(candidate, []).similar, isEmpty);
      expect(await SyncQueue(db).pending(), isEmpty);
    },
  );

  test(
    'Product references and new brands survive editing and reopening',
    () async {
      final repo = WardrobeRepository(helper);
      const item = Garment(
        id: 'tag',
        name: 'Pulover',
        newBrand: 'Brand test',
        productCode: '001/2',
        productUrl: 'https://shop.example/001',
      );
      await repo.save(item, addToWardrobe: true);
      await repo.save(item);
      await helper.close();
      final saved = (await repo.getAll()).single;
      expect(saved.productCode, '001/2');
      expect(saved.productUrl, item.productUrl);
      final brands = await (await helper.database).query(
        'brands',
        where: 'name=?',
        whereArgs: ['Brand test'],
      );
      expect(saved.brandId, brands.single['id']);
    },
  );
}
