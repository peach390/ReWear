// Model pentru un articol vestimentar evaluat.
// Aliniat cu câmpurile Persoanei 3 (SQLite / Hive):
// ID, nume, preț, link, poză, data, verdictul primit.

class ClothingItem {
  final String id;
  final String name;
  final double price;
  final String currency;
  final String? link;
  final String? imagePath;
  final DateTime date;
  final String verdict;
  final int score;

  const ClothingItem({
    required this.id,
    required this.name,
    required this.price,
    this.currency = 'RON',
    this.link,
    this.imagePath,
    required this.date,
    required this.verdict,
    required this.score,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'currency': currency,
      'link': link,
      'imagePath': imagePath,
      'date': date.toIso8601String(),
      'verdict': verdict,
      'score': score,
    };
  }

  factory ClothingItem.fromMap(Map<String, dynamic> map) {
    return ClothingItem(
      id: map['id'] as String,
      name: map['name'] as String,
      price: (map['price'] as num).toDouble(),
      currency: map['currency'] as String? ?? 'RON',
      link: map['link'] as String?,
      imagePath: map['imagePath'] as String?,
      date: DateTime.parse(map['date'] as String),
      verdict: map['verdict'] as String,
      score: (map['score'] as num?)?.toInt() ?? 0,
    );
  }
}
