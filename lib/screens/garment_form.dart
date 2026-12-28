import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/wardrobe_catalog.dart';
import '../data/wardrobe_repository.dart';
import '../theme/app_theme.dart';

class GarmentForm extends StatefulWidget {
  final WardrobeCatalog catalog;
  final WardrobeRepository repository;
  final Garment? item;
  const GarmentForm({
    super.key,
    required this.catalog,
    required this.repository,
    this.item,
  });
  @override
  State<GarmentForm> createState() => _GarmentFormState();
}

class _GarmentFormState extends State<GarmentForm> {
  final form = GlobalKey<FormState>();
  late final c = widget.catalog;
  late final old = widget.item;
  late final name = TextEditingController(text: old?.name);
  late final size = TextEditingController(text: old?.size);
  late final price = TextEditingController(
    text: old?.priceCents == null
        ? ''
        : (old!.priceCents! / 100).toStringAsFixed(2),
  );
  late final single = <String, int?>{
    'categories': c.parents[old?.subcategoryId],
    'subcategories': old?.subcategoryId,
    'brands': old?.brandId,
    'fits': old?.fitId,
    'patterns': old?.patternId,
  };
  late final multi = <String, Set<int>>{
    'colors': {...?old?.colors},
    'styles': {...?old?.styles},
    'seasons': {...?old?.seasons},
    'occasions': {...?old?.occasions},
    'materials': {...?old?.materials.keys},
  };
  late final percentages = <int, String>{
    for (final entry
        in old?.materials.entries ?? const <MapEntry<int, double?>>[])
      entry.key: entry.value?.toString() ?? '',
  };
  late final photos = [...?old?.images];
  final picked = <String, XFile>{};
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    size.dispose();
    price.dispose();
    super.dispose();
  }

  void error(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
        requestFullMetadata: false,
      );
      if (!mounted || file == null) return;
      final key = newId();
      setState(() {
        picked[key] = file;
        photos.add(key);
      });
    } catch (_) {
      if (mounted) {
        error(
          'Nu am putut deschide fotografia. Verifică permisiunile sau încearcă din galerie.',
        );
      }
    }
  }

  Future<void> remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimini articolul?'),
        content: Text(
          '„${old!.name}” va dispărea din garderobă. Evaluările și fotografiile rămân salvate.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anulează'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimină'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    try {
      await widget.repository.removeFromWardrobe(old!.id);
      if (mounted) Navigator.pop(context, 'Articol eliminat din garderobă.');
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        error('Eliminarea a eșuat. Încearcă din nou.');
      }
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final materials = <int, double?>{};
    double sum = 0;
    for (final id in multi['materials']!) {
      final input = percentages[id]?.trim().replaceAll(',', '.') ?? '';
      final value = double.tryParse(input);
      if (input.isNotEmpty &&
          (value == null || !value.isFinite || value <= 0 || value > 100)) {
        error(
          'Procentul pentru ${c.labels['materials']![id]} trebuie să fie între 0 și 100, exclusiv 0.',
        );
        return;
      }
      materials[id] = value;
      sum += value ?? 0;
    }
    if (sum > 100.000001) {
      error('Totalul materialelor depășește 100%.');
      return;
    }
    final amount = price.text.trim().replaceAll(',', '.');
    final garment = Garment(
      id: old?.id ?? newId(),
      name: name.text.trim(),
      priceCents: amount.isEmpty ? null : (double.parse(amount) * 100).round(),
      currency: old?.currency ?? 'RON',
      size: size.text.trim().isEmpty ? null : size.text.trim(),
      brandId: single['brands'],
      subcategoryId: single['subcategories'],
      productCode: old?.productCode,
      productUrl: old?.productUrl,
      fitId: single['fits'],
      patternId: single['patterns'],
      colors: multi['colors']!,
      styles: multi['styles']!,
      seasons: multi['seasons']!,
      occasions: multi['occasions']!,
      materials: materials,
      images: photos,
    );
    setState(() => busy = true);
    final created = <File>[];
    try {
      for (final key in photos.where(picked.containsKey)) {
        await c.folder.create(recursive: true);
        final target = c.photo(key);
        created.add(target);
        await picked[key]!.saveTo(target.path);
      }
      await widget.repository.save(garment, addToWardrobe: true);
    } catch (_) {
      for (final file in created) {
        await discard(file);
      }
      if (mounted) {
        setState(() => busy = false);
        error('Articolul nu a putut fi salvat. Încearcă din nou.');
      }
      return;
    }
    for (final key in old?.images ?? const <String>[]) {
      if (!photos.contains(key) && RegExp(r'^[0-9a-f]{32}$').hasMatch(key)) {
        await discard(c.photo(key));
      }
    }
    if (mounted) {
      Navigator.pop(
        context,
        old == null ? 'Articol adăugat.' : 'Modificări salvate.',
      );
    }
  }

  Future<void> discard(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      debugPrint('Fotografia locală nu a putut fi eliminată.');
    }
  }

  Widget select(String table, String title) {
    final category = single['categories'];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DropdownButtonFormField<int>(
        key: ValueKey((table, category)),
        initialValue: single[table],
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: [
          const DropdownMenuItem(value: null, child: Text('Nespecificat')),
          for (final e in c.labels[table]!.entries)
            if (table != 'subcategories' || c.parents[e.key] == category)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        validator: (value) =>
            (table == 'categories' || table == 'subcategories') && value == null
            ? 'Alege o opțiune'
            : null,
        onChanged: (id) => setState(() {
          if (table == 'categories' && category != id) {
            single['subcategories'] = null;
          }
          single[table] = id;
        }),
      ),
    );
  }

  Widget choices(String table, String title) {
    final selected = multi[table]!;
    final labels = c.labels[table]!;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: selected.isEmpty
          ? null
          : Text(selected.map((id) => labels[id]).join(', ')),
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final e in labels.entries)
              FilterChip(
                label: Text(e.value),
                selected: selected.contains(e.key),
                selectedColor: AppColors.softRose,
                onSelected: (on) => setState(() {
                  if (on) {
                    selected.add(e.key);
                  } else {
                    selected.remove(e.key);
                  }
                }),
              ),
          ],
        ),
        if (table == 'materials')
          for (final id in selected)
            Padding(
              key: ValueKey(id),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFormField(
                initialValue: percentages[id],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${labels[id]} (opțional)',
                  suffixText: '%',
                ),
                onChanged: (v) => percentages[id] = v,
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(old == null ? 'Adaugă articol' : 'Editează articolul'),
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (photos.isNotEmpty)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final key in photos)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Stack(
                                      children: [
                                        Image.file(
                                          picked.containsKey(key)
                                              ? File(picked[key]!.path)
                                              : c.photo(key),
                                          width: 150,
                                          height: 170,
                                          fit: BoxFit.cover,
                                          cacheWidth: 480,
                                          errorBuilder: (_, _, _) =>
                                              const SizedBox(
                                                width: 150,
                                                height: 170,
                                                child: Icon(Icons.broken_image),
                                              ),
                                        ),
                                        Positioned(
                                          right: 4,
                                          top: 4,
                                          child: IconButton.filled(
                                            tooltip: 'Elimină fotografia',
                                            onPressed: () => setState(() {
                                              photos.remove(key);
                                              picked.remove(key);
                                            }),
                                            icon: const Icon(Icons.close),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: () => pick(ImageSource.camera),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Cameră'),
                          ),
                          TextButton.icon(
                            onPressed: () => pick(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Galerie'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: name,
                        decoration: const InputDecoration(
                          labelText: 'Denumire *',
                          hintText: 'Ex. Pulover bej',
                        ),
                        validator: (v) => v!.trim().isEmpty
                            ? 'Introdu denumirea articolului'
                            : null,
                      ),
                      select('categories', 'Categorie *'),
                      if (single['categories'] != null)
                        select('subcategories', 'Subcategorie *'),
                      select('brands', 'Brand'),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: size,
                              decoration: const InputDecoration(
                                labelText: 'Mărime',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: price,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Preț (${old?.currency ?? 'RON'})',
                              ),
                              validator: (v) =>
                                  v!.trim().isEmpty ||
                                      RegExp(r'^\d{1,9}([.,]\d{1,2})?$')
                                          .hasMatch(v.trim())
                                  ? null
                                  : 'Ex. 99,90',
                            ),
                          ),
                        ],
                      ),
                      select('fits', 'Croială'),
                      select('patterns', 'Imprimeu'),
                      const SizedBox(height: 12),
                      choices('colors', 'Culori'),
                      choices('materials', 'Materiale'),
                      choices('styles', 'Stiluri'),
                      choices('seasons', 'Anotimpuri'),
                      choices('occasions', 'Ocazii'),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: busy ? null : save,
                        child: Text(busy ? 'Se procesează…' : 'Salvează'),
                      ),
                      if (old != null)
                        TextButton.icon(
                          onPressed: remove,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Elimină din garderobă'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
