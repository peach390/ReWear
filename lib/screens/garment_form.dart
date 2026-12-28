import 'dart:io';
import 'dart:typed_data';

import '../services/garment_recognition.dart';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/wardrobe_catalog.dart';
import '../data/wardrobe_repository.dart';
import '../theme/app_theme.dart';

class GarmentForm extends StatefulWidget {
  final WardrobeCatalog catalog;
  final WardrobeRepository repository;
  final Garment? item;
  final Garment? draft;
  final Future<void> Function(Garment)? onEvaluate;
  final Future<XFile?> Function(ImageSource)? pickPhoto;
  final bool? autoRecognize;
  final ValueChanged<bool>? onPreference;
  final Future<GarmentSuggestion?> Function(Uint8List, WardrobeCatalog)
  recognize;
  const GarmentForm({
    this.onEvaluate,
    this.pickPhoto,
    this.autoRecognize,
    this.onPreference,
    this.recognize = recognizeGarment,
    super.key,
    required this.catalog,
    required this.repository,
    this.item,
    this.draft,
  });
  @override
  State<GarmentForm> createState() => _GarmentFormState();
}

class _GarmentFormState extends State<GarmentForm> {
  final form = GlobalKey<FormState>();
  late final c = widget.catalog;
  late final old = widget.item;
  late final initial = old ?? widget.draft;
  late final name = TextEditingController(text: initial?.name);
  late final size = TextEditingController(text: initial?.size);
  late final price = TextEditingController(
    text: initial?.priceCents == null
        ? ''
        : (initial!.priceCents! / 100).toStringAsFixed(2),
  );
  late final single = <String, int?>{
    'categories': c.parents[initial?.subcategoryId],
    'subcategories': initial?.subcategoryId,
    'brands': initial?.newBrand == null ? initial?.brandId : -1,
    'fits': initial?.fitId,
    'patterns': initial?.patternId,
  };
  late final multi = <String, Set<int>>{
    'colors': {...?initial?.colors},
    'styles': {...?initial?.styles},
    'seasons': {...?initial?.seasons},
    'occasions': {...?initial?.occasions},
    'materials': {...?initial?.materials.keys},
  };
  late final percentages = <int, String>{
    for (final entry
        in initial?.materials.entries ?? const <MapEntry<int, double?>>[])
      entry.key: entry.value?.toString() ?? '',
  };
  late final photos = [...?initial?.images];
  final picked = <String, XFile>{};
  bool busy = false;
  late bool? automatic = widget.autoRecognize;
  String? analyzing;
  String? status;
  int request = 0;
  final touched = <String>{};

  Future<void> enableRecognition() async {
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recunoaștere automată'),
        content: Text(
          widget.onEvaluate != null
              ? 'Prima fotografie a articolului va fi trimisă în format redus la Google Gemini. Evită imaginile cu persoane sau informații private.'
              : 'Cât timp garderoba este deschisă, prima fotografie a fiecărui articol nou va fi trimisă în format redus la Google Gemini. Evită imaginile cu persoane sau informații private. Poți opri analiza oricând pentru fotografiile viitoare.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Completez manual'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Activează'),
          ),
        ],
      ),
    );
    if (!mounted || busy) return;
    setAutomatic(allow == true);
    if (allow == true && photos.isNotEmpty) await analyze(photos.first);
  }

  void setAutomatic(bool value) {
    widget.onPreference?.call(value);
    setState(() {
      automatic = value;
      request++;
      analyzing = null;
      status = null;
    });
  }

  Future<void> analyze(String key) async {
    final token = ++request;
    setState(() {
      analyzing = key;
      status = null;
    });
    try {
      final bytes =
          await (picked[key]?.readAsBytes() ?? c.photo(key).readAsBytes());
      if (!mounted || token != request || busy) return;
      final suggestion = await widget
          .recognize(bytes, c)
          .timeout(const Duration(seconds: 20));
      if (!mounted || token != request || busy) return;
      if (suggestion == null) {
        status = 'Nu am identificat o piesă clară. Încearcă o poză cu un singur articol.';
        return;
      }
      var changed = false;
      if (name.text.trim().isEmpty &&
          !touched.contains('name') &&
          suggestion.name.isNotEmpty) {
        name.text = suggestion.name;
        changed = true;
      }
      for (final key in ['categories', 'subcategories', 'fits', 'patterns']) {
        final value = suggestion.single[key];
        if (value == null || single[key] != null || touched.contains(key)) {
          continue;
        }
        if (key == 'subcategories' &&
            c.parents[value] != single['categories']) {
          continue;
        }
        single[key] = value;
        changed = true;
      }
      for (final e in suggestion.multi.entries) {
        if (!touched.contains(e.key) &&
            multi[e.key]!.isEmpty &&
            e.value.isNotEmpty) {
          multi[e.key]!.addAll(e.value);
          changed = true;
        }
      }
      status = changed
          ? 'Am completat câmpurile libere. Verifică sugestiile înainte de salvare.'
          : 'Nu am găsit alte detalii de completat.';
    } catch (_) {
      if (mounted && token == request) {
        status =
            'Analiza nu este disponibilă. Poți reîncerca sau completa manual.';
      }
    } finally {
      if (mounted && token == request) setState(() => analyzing = null);
    }
  }

  Widget recognitionPanel() => Column(
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Recunoaștere AI'),
        subtitle: const Text('Prima fotografie • Google Gemini'),
        value: automatic == true,
        onChanged: (enabled) {
          if (enabled) {
            enableRecognition();
          } else {
            setAutomatic(false);
          }
        },
      ),
      if (analyzing != null) const LinearProgressIndicator(),
      if (analyzing != null || status != null)
        Text(
          analyzing != null ? 'Identific articolul…' : status!,
          textAlign: TextAlign.center,
        ),
      if (automatic == true && analyzing == null && photos.isNotEmpty)
        TextButton.icon(
          onPressed: () => analyze(photos.first),
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Analizează prima fotografie'),
        ),
    ],
  );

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
      final file =
          await (widget.pickPhoto?.call(source) ??
              ImagePicker().pickImage(
                source: source,
                maxWidth: 1600,
                maxHeight: 1600,
                imageQuality: 82,
                requestFullMetadata: false,
              ));
      if (!mounted || file == null) return;
      final key = newId();
      setState(() {
        picked[key] = file;
        photos.add(key);
      });
      if (photos.length == 1 && old == null) {
        if (automatic == null) {
          await enableRecognition();
        } else if (automatic == true) {
          await analyze(key);
        }
      }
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
      brandId: single['brands'] == -1 ? null : single['brands'],
      newBrand: single['brands'] == -1 ? initial?.newBrand : null,
      subcategoryId: single['subcategories'],
      productCode: initial?.productCode,
      productUrl: initial?.productUrl,
      fitId: single['fits'],
      patternId: single['patterns'],
      colors: multi['colors']!,
      styles: multi['styles']!,
      seasons: multi['seasons']!,
      occasions: multi['occasions']!,
      materials: materials,
      images: widget.onEvaluate == null ? photos : const [],
    );
    setState(() => busy = true);
    final evaluate = widget.onEvaluate;
    if (evaluate != null) {
      try {
        await evaluate(garment);
      } catch (_) {
        if (mounted) error('Nu am putut citi garderoba. Încearcă din nou.');
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }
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
        key: ValueKey((table, category, single[table])),
        initialValue: single[table],
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: [
          const DropdownMenuItem(value: null, child: Text('Nespecificat')),
          if (table == 'brands' && initial?.newBrand != null)
            DropdownMenuItem(value: -1, child: Text(initial!.newBrand!)),
          for (final e in c.labels[table]!.entries)
            if (table != 'subcategories' || c.parents[e.key] == category)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        validator: (value) =>
            (table == 'categories' || table == 'subcategories') && value == null
            ? 'Alege o opțiune'
            : null,
        onChanged: (id) => setState(() {
          touched.add(table);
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
                  touched.add(table);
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
        title: Text(
          widget.onEvaluate != null
              ? 'Evaluează un articol'
              : old == null
              ? 'Adaugă articol'
              : 'Editează articolul',
        ),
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
                      if (widget.onEvaluate != null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Text(
                            'Adaugă o fotografie sau completează manual. Produsul analizat nu se salvează în garderobă sau în istoric.',
                          ),
                        ),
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
                                              if (photos.first == key) {
                                                request++;
                                                analyzing = null;
                                                status = null;
                                              }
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
                      recognitionPanel(),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: name,
                        onChanged: (_) => touched.add('name'),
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
                        child: Text(
                          busy
                              ? 'Se procesează…'
                              : widget.onEvaluate != null
                              ? 'Compară cu garderoba'
                              : 'Salvează',
                        ),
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
