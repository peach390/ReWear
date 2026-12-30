import 'package:sqflite/sqflite.dart';

import 'catalog.dart';

// sqflite runs onCreate and onUpgrade inside a transaction.
Future<void> createVersion3(Database db) async {
  final batch = db.batch();
  for (final table in ['brands', 'patterns', 'fits', 'occasions']) {
    batch.execute(
      'CREATE TABLE $table(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE)',
    );
  }
  batch.execute('ALTER TABLE colors ADD COLUMN family TEXT');
  batch.execute('ALTER TABLE colors ADD COLUMN hex TEXT');
  batch.execute('''CREATE TABLE clothing_items(
    id TEXT PRIMARY KEY NOT NULL CHECK(length(trim(id)) > 0),
    name TEXT NOT NULL CHECK(length(trim(name)) > 0),
    subcategory_id INTEGER REFERENCES subcategories(id),
    brand_id INTEGER REFERENCES brands(id),
    pattern_id INTEGER REFERENCES patterns(id),
    fit_id INTEGER REFERENCES fits(id),
    size TEXT, product_url TEXT, product_code TEXT,
    price_cents INTEGER CHECK(typeof(price_cents)='integer' AND price_cents>=0 OR price_cents IS NULL),
    currency TEXT NOT NULL DEFAULT 'RON',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
  )''');
  batch.execute(
    'CREATE INDEX by_product ON clothing_items(brand_id,product_code)',
  );
  batch.execute('CREATE INDEX by_type ON clothing_items(subcategory_id)');
  for (final entry in const {
    'colors': 'color',
    'materials': 'material',
    'styles': 'style',
    'seasons': 'season',
    'occasions': 'occasion',
  }.entries) {
    final table = entry.key;
    final key = '${entry.value}_id';
    final extra = table == 'materials'
        ? 'percentage REAL CHECK(percentage>0 AND percentage<=100),'
        : '';
    batch.execute('''CREATE TABLE item_$table(
      item_id TEXT NOT NULL REFERENCES clothing_items(id) ON DELETE CASCADE,
      $key INTEGER NOT NULL REFERENCES $table(id),
      $extra PRIMARY KEY(item_id,$key)
    )''');
    batch.execute('CREATE INDEX by_$table ON item_$table($key,item_id)');
  }
  for (final action in ['INSERT', 'UPDATE']) {
    batch.execute(
      '''CREATE TRIGGER check_material_$action AFTER $action ON item_materials
      WHEN (SELECT SUM(percentage) FROM item_materials WHERE item_id=NEW.item_id)>100.000001
      BEGIN SELECT RAISE(ABORT,'Material total exceeds 100%'); END''',
    );
  }
  batch.execute('''CREATE TABLE item_images(
    item_id TEXT NOT NULL REFERENCES clothing_items(id) ON DELETE CASCADE,
    position INTEGER NOT NULL DEFAULT 0 CHECK(position>=0),
    path TEXT NOT NULL CHECK(length(trim(path))>0),
    PRIMARY KEY(item_id,position)
  )''');
  batch.execute('''CREATE TABLE wardrobe_items(
    item_id TEXT NOT NULL PRIMARY KEY REFERENCES clothing_items(id) ON DELETE CASCADE,
    added_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    purchase_date TEXT, purchase_price_cents INTEGER CHECK(purchase_price_cents>=0),
    wear_count INTEGER NOT NULL DEFAULT 0 CHECK(wear_count>=0),
    last_worn_at TEXT
  )''');
  batch.execute("""CREATE TABLE evaluations(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id TEXT NOT NULL REFERENCES clothing_items(id) ON DELETE RESTRICT,
    evaluated_at TEXT NOT NULL,
    questionnaire_score INTEGER NOT NULL CHECK(typeof(questionnaire_score)='integer' AND questionnaire_score BETWEEN 0 AND 6),
    similarity_score REAL CHECK(similarity_score BETWEEN 0 AND 100),
    compatibility_score REAL CHECK(compatibility_score BETWEEN 0 AND 100),
    final_score REAL CHECK(final_score BETWEEN 0 AND 100),
    verdict TEXT NOT NULL CHECK(verdict IN ('buy','wait','skip'))
  )""");
  batch.execute(
    'CREATE INDEX recent ON evaluations(evaluated_at DESC,id DESC)',
  );
  batch.execute('CREATE INDEX by_item ON evaluations(item_id)');
  batch.execute(
    'CREATE TABLE questions(id INTEGER PRIMARY KEY, prompt TEXT NOT NULL UNIQUE)',
  );
  batch.execute('''CREATE TABLE evaluation_answers(
    evaluation_id INTEGER NOT NULL REFERENCES evaluations(id) ON DELETE CASCADE,
    question_id INTEGER NOT NULL REFERENCES questions(id),
    answer INTEGER NOT NULL CHECK(answer IN (0,1)),
    PRIMARY KEY(evaluation_id,question_id)
  )''');
  batch.execute("""CREATE TABLE evaluation_matches(
    evaluation_id INTEGER NOT NULL REFERENCES evaluations(id) ON DELETE CASCADE,
    item_id TEXT NOT NULL REFERENCES clothing_items(id) ON DELETE CASCADE,
    kind TEXT NOT NULL CHECK(kind IN ('similar','compatible')),
    score REAL NOT NULL CHECK(score BETWEEN 0 AND 100),
    PRIMARY KEY(evaluation_id,item_id,kind)
  )""");
  for (final entry in const {
    'color': 'colors',
    'subcategory': 'subcategories',
    'style': 'styles',
  }.entries) {
    batch.execute('''CREATE TABLE ${entry.key}_compatibility(
      first_id INTEGER NOT NULL REFERENCES ${entry.value}(id),
      second_id INTEGER NOT NULL REFERENCES ${entry.value}(id),
      score REAL NOT NULL CHECK(score BETWEEN 0 AND 100),
      CHECK(first_id<=second_id), PRIMARY KEY(first_id,second_id)
    )''');
  }
  seedCatalog(batch);
  await batch.commit(noResult: true);
}
