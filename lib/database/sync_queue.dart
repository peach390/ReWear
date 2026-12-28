import 'package:sqflite/sqflite.dart';

enum SyncEntity { garment, evaluation }

// Each garment includes its wardrobe membership, attributes and image list.
// An evaluation includes its answers and matches. Never reuse local integer
// primary keys as document IDs across devices.
Future<void> createVersion4(Database db) async {
  await db.execute("""
    CREATE TABLE sync_entries (
      entity TEXT NOT NULL CHECK(entity IN ('garment','evaluation')),
      local_id TEXT NOT NULL,
      document_id TEXT NOT NULL UNIQUE DEFAULT (lower(hex(randomblob(16)))),
      revision INTEGER NOT NULL DEFAULT 1,
      pending INTEGER NOT NULL DEFAULT 1 CHECK(pending IN (0,1)),
      deleted INTEGER NOT NULL DEFAULT 0 CHECK(deleted IN (0,1)),
      updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY(entity,local_id)
    )
  """);
  await db.execute(
    'CREATE INDEX sync_pending ON sync_entries(pending,updated_at)',
  );
  for (final entity in SyncEntity.values) {
    final table = entity == SyncEntity.garment
        ? 'clothing_items'
        : 'evaluations';
    await db.execute(
      'INSERT INTO sync_entries(entity,local_id) SELECT ?,id FROM $table',
      [entity.name],
    );
  }
}

// Call in the same transaction as the change, after all child rows are saved.
Future<void> recordChange(
  Transaction txn,
  SyncEntity entity,
  String id, {
  bool deleted = false,
}) async {
  final count = await txn.rawUpdate(
    '''
    UPDATE sync_entries SET revision=revision+1, pending=1, deleted=?, updated_at=CURRENT_TIMESTAMP
    WHERE entity=? AND local_id=?
  ''',
    [deleted ? 1 : 0, entity.name, id],
  );
  if (count == 0) {
    await txn.insert('sync_entries', {
      'entity': entity.name,
      'local_id': id,
      'deleted': deleted ? 1 : 0,
    });
  }
}

typedef PendingChange = ({
  SyncEntity entity,
  String localId,
  String documentId,
  int revision,
  bool deleted,
});

class SyncQueue {
  final Database db;
  SyncQueue(this.db);

  Future<List<PendingChange>> pending() async {
    final rows = await db.query(
      'sync_entries',
      where: 'pending=1',
      orderBy: 'updated_at, rowid',
    );
    return [
      for (final row in rows)
        (
          entity: SyncEntity.values.byName(row['entity'] as String),
          localId: row['local_id'] as String,
          documentId: row['document_id'] as String,
          revision: row['revision'] as int,
          deleted: row['deleted'] == 1,
        ),
    ];
  }

  // An older upload must never clear a more recent offline edit.
  Future<bool> acknowledge(PendingChange change) async {
    final count = await db.update(
      'sync_entries',
      {'pending': 0},
      where: 'document_id=? AND revision=? AND pending=1',
      whereArgs: [change.documentId, change.revision],
    );
    return count == 1;
  }
}
