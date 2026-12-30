import 'product_entry.dart';

import 'package:material_ui/material_ui.dart';

import '../data/wardrobe_catalog.dart';
import '../data/wardrobe_repository.dart';
import '../database/database_helper.dart';
import '../theme/app_theme.dart';
import 'garment_form.dart';

class WardrobeScreen extends StatefulWidget {
  final DatabaseHelper database;
  const WardrobeScreen({super.key, required this.database});
  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  late final repo = WardrobeRepository(widget.database);
  late Future<WardrobeCatalog> loading = load();
  List<Garment> items = [];
  bool? autoRecognize;
  int? category;
  String query = '';
  final search = TextEditingController();

  Future<WardrobeCatalog> load() async {
    final catalog = await WardrobeCatalog.load(widget.database);
    items = await repo.getAll();
    return catalog;
  }

  void reload() => setState(() => loading = load());

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> edit(WardrobeCatalog catalog, [Garment? item]) async {
    Widget form(Garment? draft) => GarmentForm(
      catalog: catalog,
      repository: repo,
      item: item,
      draft: draft,
      autoRecognize: autoRecognize,
      onPreference: (enabled) => autoRecognize = enabled,
    );
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => item != null
            ? form(null)
            : ProductEntry(
                title: 'Adaugă articol',
                catalog: catalog,
                form: form,
              ),
      ),
    );
    if (!mounted || result == null) return;
    search.clear();
    query = '';
    category = null;
    reload();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<WardrobeCatalog>(
    future: loading,
    builder: (context, state) {
      final c = state.data;
      final ready =
          c != null &&
          state.connectionState == ConnectionState.done &&
          !state.hasError;
      return Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(title: const Text('Garderoba mea')),
        floatingActionButton: ready && items.isNotEmpty
            ? FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => edit(c),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă articol'),
              )
            : null,
        body: SafeArea(
          child: state.hasError
              ? Center(
                  child: TextButton(
                    onPressed: reload,
                    child: const Text('Garderoba nu s-a încărcat. Reîncearcă'),
                  ),
                )
              : !ready
              ? const Center(child: CircularProgressIndicator())
              : content(c),
        ),
      );
    },
  );

  Widget content(WardrobeCatalog c) {
    if (items.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 58,
                backgroundColor: AppColors.powderPink,
                child: Icon(
                  Icons.checkroom_rounded,
                  size: 60,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Prima piesă din garderobă',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Începe cu o haină pe care o porți des. Poți adăuga o fotografie acum sau mai târziu.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => edit(c),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă articol'),
              ),
            ],
          ),
        ),
      );
    }
    final categories = c.labels['categories']!;
    final available = items.map((i) => c.parents[i.subcategoryId]).toSet();
    final visible = items.where((i) {
      final parent = c.parents[i.subcategoryId];
      final terms = [
        i.name,
        c.labels['brands']![i.brandId],
        categories[parent],
        c.labels['subcategories']![i.subcategoryId],
        for (final id in i.colors) c.labels['colors']![id],
      ];
      return (category == null || parent == category) &&
          terms.whereType<String>().join(' ').toLowerCase().contains(query);
    }).toList();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          sliver: SliverToBoxAdapter(
            child: TextField(
              controller: search,
              onChanged: (value) =>
                  setState(() => query = value.trim().toLowerCase()),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Caută articol, brand, culoare…',
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                for (final id in <int?>[
                  null,
                  ...categories.keys.where(available.contains),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      showCheckmark: false,
                      selectedColor: AppColors.softRose,
                      label: Text(
                        id == null
                            ? 'Toate (${items.length})'
                            : categories[id]!,
                      ),
                      selected: category == id,
                      onSelected: (_) => setState(() => category = id),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          const SliverToBoxAdapter(
            child: Center(child: Text('Nu am găsit articole potrivite.')),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 104),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              mainAxisExtent: 238,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
            ),
            itemCount: visible.length,
            itemBuilder: (_, index) {
              final item = visible[index];
              final info = [
                c.labels['brands']![item.brandId],
                item.size,
                c.labels['subcategories']![item.subcategoryId],
              ].whereType<String>().join(' · ');
              const fallback = Center(
                child: Icon(
                  Icons.checkroom,
                  size: 54,
                  color: AppColors.primary,
                ),
              );
              return Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppColors.mutedLilac),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => edit(c, item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ColoredBox(
                          color: AppColors.powderPink,
                          child: item.images.isEmpty
                              ? fallback
                              : Image.file(
                                  c.photo(item.images.first),
                                  fit: BoxFit.cover,
                                  cacheWidth: 540,
                                  errorBuilder: (_, _, _) => fallback,
                                ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              info,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
