import 'package:material_ui/material_ui.dart';
import '../models/clothing_item.dart';

// Listă goală momentan pentru ecranul de istoric.
// Când Persoana 3 finalizează baza de date locală (SQLite / Hive),
// se înlocuiesc doar metodele getAll, save și delete de aici.

class MockHistoryRepository {
  MockHistoryRepository._();

  static final MockHistoryRepository instance = MockHistoryRepository._();

  final ValueNotifier<List<ClothingItem>> itemsNotifier =
      ValueNotifier<List<ClothingItem>>([]);

  List<ClothingItem> getAll() => List.unmodifiable(itemsNotifier.value);

  void save(ClothingItem item) {
    itemsNotifier.value = [item, ...itemsNotifier.value];
  }

  void delete(String id) {
    itemsNotifier.value =
        itemsNotifier.value.where((item) => item.id != id).toList();
  }
}
