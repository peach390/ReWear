import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../data/wardrobe_repository.dart';

typedef PairScores = Map<(int, int), double>;
(int, int) _pair(int a, int b) => (min(a, b), max(a, b));

class MatchResult {
  final Garment item;
  final int score, coverage;
  final List<String> reasons;
  const MatchResult(this.item, this.score, this.coverage, this.reasons);
}

class Analysis {
  final List<MatchResult> similar = [], compatible = [];
  int missingDetails = 0;
}

class _Score {
  int coverage = 0;
  double points = 0;
  final reasons = <String>[];
  void add(int weight, double? value, String reason) {
    if (value == null) return;
    coverage += weight;
    points += weight * value;
    if (value >= 0.7) reasons.add(reason);
  }

  MatchResult result(Garment item) =>
      MatchResult(item, (points / coverage * 100).round(), coverage, reasons);
}

double? _equal(int? a, int? b) => a == null || b == null
    ? null
    : a == b
    ? 1
    : 0;
double? _overlap(Set<int> a, Set<int> b) => a.isEmpty || b.isEmpty
    ? null
    : a.intersection(b).length / a.union(b).length;
double? _shared(Set<int> a, Set<int> b) => a.isEmpty || b.isEmpty
    ? null
    : a.intersection(b).isEmpty
    ? 0
    : 1;

// Average the best match for each attribute in both directions.
double? _agreement(Set<int> a, Set<int> b, PairScores rules) {
  final values = <double>[];
  void collect(Set<int> from, Set<int> to) {
    for (final id in from) {
      final scores = to
          .map((other) => rules[_pair(id, other)])
          .whereType<double>();
      if (scores.isNotEmpty) values.add(scores.reduce(max));
    }
  }

  collect(a, b);
  collect(b, a);
  return values.isEmpty ? null : values.reduce((x, y) => x + y) / values.length;
}

class WardrobeAnalysis {
  final PairScores types, colors, styles;
  final Map<int, int> parents;
  final Map<int, String> families;
  WardrobeAnalysis._(
    this.types,
    this.colors,
    this.styles,
    this.parents,
    this.families,
  );

  static Future<WardrobeAnalysis> load(Database db) async {
    Future<PairScores> rules(String table) async => {
      for (final row in await db.query('${table}_compatibility'))
        (row['first_id'] as int, row['second_id'] as int):
            (row['score'] as num) / 100,
    };
    return WardrobeAnalysis._(
      await rules('subcategory'),
      await rules('color'),
      await rules('style'),
      {
        for (final row in await db.query('subcategories'))
          row['id'] as int: row['category_id'] as int,
      },
      {
        for (final row in await db.query('colors'))
          row['id'] as int: (row['family'] ?? row['name']) as String,
      },
    );
  }

  double? _colorSimilarity(Set<int> a, Set<int> b) {
    final exact = _overlap(a, b);
    if (exact == null) return null;
    final first = a.map((id) => families[id]).whereType<String>().toSet();
    final second = b.map((id) => families[id]).whereType<String>().toSet();
    if (first.isEmpty || second.isEmpty) return exact;
    return max(
      exact,
      0.8 * first.intersection(second).length / first.union(second).length,
    );
  }

  Analysis compare(Garment candidate, List<Garment> wardrobe) {
    final result = Analysis();
    final a = candidate.subcategoryId;
    for (final item in wardrobe) {
      if (item.id == candidate.id) continue;
      final b = item.subcategoryId;
      if (a == null || b == null) {
        result.missingDetails++;
        continue;
      }
      final same = a == b;
      final type = types[_pair(a, b)] ?? 0;
      final comparable =
          same || (parents[a] != null && parents[a] == parents[b] && type == 0);
      if (comparable) {
        final score = _Score()
          ..add(30, same ? 1 : 0.4, 'același tip')
          ..add(
            25,
            _colorSimilarity(candidate.colors, item.colors),
            'culori similare',
          )
          ..add(15, _equal(candidate.fitId, item.fitId), 'aceeași croială')
          ..add(
            10,
            _overlap(
              candidate.materials.keys.toSet(),
              item.materials.keys.toSet(),
            ),
            'materiale similare',
          )
          ..add(10, _overlap(candidate.styles, item.styles), 'stil similar')
          ..add(
            5,
            _equal(candidate.patternId, item.patternId),
            'același imprimeu',
          )
          ..add(
            5,
            _overlap(candidate.seasons, item.seasons),
            'aceleași anotimpuri',
          );
        if (score.coverage < 50) {
          result.missingDetails++;
          continue;
        }
        final match = score.result(item);
        if (match.score >= 60) result.similar.add(match);
      } else if (type > 0) {
        final score = _Score()
          ..add(30, type, 'piese complementare')
          ..add(
            25,
            _agreement(candidate.colors, item.colors, colors),
            'culori armonioase',
          )
          ..add(
            20,
            _agreement(candidate.styles, item.styles, styles),
            'stiluri compatibile',
          )
          ..add(15, _shared(candidate.seasons, item.seasons), 'anotimp comun')
          ..add(
            10,
            _shared(candidate.occasions, item.occasions),
            'ocazie comună',
          );
        if (score.coverage < 50) {
          result.missingDetails++;
          continue;
        }
        final match = score.result(item);
        if (match.score >= 70) result.compatible.add(match);
      }
    }
    for (final list in [result.similar, result.compatible]) {
      list.sort(
        (a, b) => a.score != b.score
            ? b.score.compareTo(a.score)
            : b.coverage.compareTo(a.coverage),
      );
    }
    return result;
  }
}
