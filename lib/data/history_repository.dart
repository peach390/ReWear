import '../database/sync_queue.dart';
import '../database/database_helper.dart';
import '../models/clothing_item.dart';

enum Verdict {
  buy('Ia-l!'),
  wait('Mai gândește-te'),
  skip('Nu cumpăra');

  const Verdict(this.label);
  final String label;
}

typedef HistoryEntry = ({int evaluationId, ClothingItem item});

class HistoryRepository {
  final DatabaseHelper helper;
  HistoryRepository(this.helper);

  Future<int> save({
    required String itemId,
    required Verdict verdict,
    required int score,
    double? similarity,
    double? compatibility,
    double? finalScore,
    Map<int, bool> answers = const {},
  }) async {
    final db = await helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert('evaluations', {
        'item_id': itemId,
        'verdict': verdict.name,
        'questionnaire_score': score,
        'evaluated_at': DateTime.now().toUtc().toIso8601String(),
        'similarity_score': similarity,
        'compatibility_score': compatibility,
        'final_score': finalScore,
      });
      for (final answer in answers.entries) {
        await txn.insert('evaluation_answers', {
          'evaluation_id': id,
          'question_id': answer.key,
          'answer': answer.value ? 1 : 0,
        });
      }
      await recordChange(txn, SyncEntity.evaluation, id.toString());
      return id;
    });
  }

  Future<List<HistoryEntry>> getAll() async {
    final db = await helper.database;
    final rows = await db.rawQuery('''
      SELECT e.id AS evaluation_id, i.id, i.name, i.price_cents, i.currency,
        i.product_url, e.evaluated_at, e.verdict, e.questionnaire_score,
        (SELECT path FROM item_images WHERE item_id=i.id ORDER BY position LIMIT 1) AS photo
      FROM evaluations e JOIN clothing_items i ON i.id=e.item_id
      ORDER BY e.evaluated_at DESC,e.id DESC
    ''');
    return [
      for (final row in rows)
        (
          evaluationId: row['evaluation_id'] as int,
          item: ClothingItem(
            id: row['id'] as String,
            name: row['name'] as String,
            price: ((row['price_cents'] as int?) ?? 0) / 100,
            currency: row['currency'] as String,
            link: row['product_url'] as String?,
            imagePath: row['photo'] as String?,
            date: DateTime.parse(row['evaluated_at'] as String).toLocal(),
            verdict: Verdict.values.byName(row['verdict'] as String).label,
            score: row['questionnaire_score'] as int,
          ),
        ),
    ];
  }

  Future<void> delete(int evaluationId) async {
    final db = await helper.database;
    await db.transaction((txn) async {
      final count = await txn.delete(
        'evaluations',
        where: 'id=?',
        whereArgs: [evaluationId],
      );
      if (count > 0) {
        await recordChange(
          txn,
          SyncEntity.evaluation,
          evaluationId.toString(),
          deleted: true,
        );
      }
    });
  }
}
