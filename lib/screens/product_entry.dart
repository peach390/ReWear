import 'dart:typed_data';

import '../services/store_page.dart';
import '../services/garment_recognition.dart';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/wardrobe_catalog.dart';
import '../data/wardrobe_repository.dart';
import '../services/product_lookup.dart';
import '../theme/app_theme.dart';

class ProductEntry extends StatefulWidget {
  final WardrobeCatalog catalog;
  final Widget Function(Garment?) form;
  final String title;
  const ProductEntry({
    super.key,
    required this.catalog,
    required this.form,
    required this.title,
  });
  @override
  State<ProductEntry> createState() => _ProductEntryState();
}

class _ProductEntryState extends State<ProductEntry> {
  final brand = TextEditingController(),
      code = TextEditingController(),
      link = TextEditingController();
  ProductDetails details = const ProductDetails();
  ProductDetails? labelData;
  StorePage? page;
  Uint8List? preview;
  bool busy = false, lookup = false;
  String? message;
  @override
  void dispose() {
    brand.dispose();
    code.dispose();
    link.dispose();
    super.dispose();
  }

  Future<void> next(Garment? draft) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => widget.form(draft)),
    );
    if (mounted && result != null) Navigator.pop(context, result);
  }

  void reset() {
    brand.clear();
    code.clear();
    link.clear();
    labelData = null;
    page = null;
    preview = null;
    details = const ProductDetails();
    message = null;
    lookup = true;
  }

  Future<void> scan() async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _Scanner()),
    );
    if (!mounted || raw == null) return;
    setState(() {
      reset();
      final url = productLink(raw);
      final ref = productReference(raw);
      if (url != null) {
        link.text = url.toString();
        message = 'Verifică domeniul înainte de import: ${url.host}';
      } else if (ref != null) {
        code.text = ref;
        message =
            'Am găsit o referință. Adaugă marca pentru o căutare mai precisă.';
      } else {
        message = 'Codul nu conține un link HTTPS de produs sau o referință recunoscută.';
      }
    });
  }

  Future<void> label() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Trimite la Google Gemini doar eticheta sau captura paginii produsului, fără date personale. Vom citi marca, referința, mărimea și compoziția vizibile.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Fotografiază și analizează'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Alege din galerie și analizează'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      setState(reset);
      await extract(file: file);
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Nu am putut deschide fotografia. Verifică permisiunile.',
        );
      }
    }
  }

  Future<void> extract({XFile? file}) async {
    final url = file == null ? productLink(link.text) : null;
    if (file == null && url == null) {
      setState(() => message = 'Introdu un link HTTPS public către produs.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      FocusScope.of(context).unfocus();
      final store = url == null ? null : await identifyPage(url);
      final data =
          store?.details ??
          await readLabel(
            widget.catalog,
            await file!.readAsBytes(),
          ).timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (data.name.isEmpty &&
          data.brand.isEmpty &&
          data.code.isEmpty &&
          data.materials.isEmpty &&
          data.garment == null &&
          data.size.isEmpty &&
          data.price.isEmpty) {
        throw const FormatException();
      }
      var different = false;
      if (url != null &&
          code.text.trim().isNotEmpty &&
          data.code.isNotEmpty &&
          code.text.trim().toLowerCase() != data.code.toLowerCase()) {
        final accept = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Referințe diferite'),
            content: Text(
              'Ai căutat ${code.text}. Pagina indică ${data.code}. Folosești produsul din pagină?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Anulează'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Importă'),
              ),
            ],
          ),
        );
        if (!mounted || accept != true) return;
        different = true;
      }
      page = store;
      preview = null;
      if (file != null) labelData = data;
      if (different) labelData = null;
      details = url != null && labelData != null
          ? data.withLabel(labelData!)
          : data;
      if (data.brand.isNotEmpty) brand.text = data.brand;
      if (data.code.isNotEmpty) code.text = data.code;
      message =
          'Verifică datele extrase. ${data.name} ${data.size.isEmpty ? '' : '• Mărime ${data.size}'}';
      if (store != null) {
        message =
            'Denumire găsită: ${store.details.name}. Verifică dacă este produsul dorit.';
        if (store.image == null) {
          message =
              '$message Nu am obținut fotografia produsului. Alege o poză sau o captură.';
        } else {
          try {
            final image = await loadStorePhoto(store.image!);
            if (mounted) preview = image;
          } catch (_) {
            message = '$message Fotografia magazinului nu s-a încărcat.';
          }
        }
      }
    } on StoreFailure catch (e) {
      if (mounted) {
        message = '${e.message} Poți folosi o fotografie sau o captură.';
      }
    } catch (_) {
      if (mounted) {
        message = file == null
            ? 'Importul a eșuat. Poți continua cu o fotografie.'
            : 'Nu am putut citi eticheta. Încearcă o poză mai clară sau scrie referința.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> analyzePhoto([ImageSource? source]) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      Uint8List? bytes = preview;
      if (source != null) {
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          requestFullMetadata: false,
        );
        if (file == null || !mounted) return;
        bytes = await file.readAsBytes();
      }
      if (bytes == null || !mounted) return;
      final visual = await recognizeGarment(
        bytes,
        widget.catalog,
      ).timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (visual == null) {
        message = 'Nu disting articolul. Alege o imagine mai clară.';
        return;
      }
      details = details.withPhoto(visual);
      message = 'Am analizat fotografia. Verifică datele în formular.';
    } catch (_) {
      if (mounted) message = 'Fotografia nu a putut fi analizată. Datele anterioare au fost păstrate.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) setState(() => message = 'Nu am putut deschide browserul.');
  }

  Widget option(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback action,
  ) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    color: AppColors.powderPink,
    elevation: 0,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: action,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  'Cum identificăm articolul?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 18),
                option(
                  Icons.edit_outlined,
                  'Introdu manual',
                  'Completează datele sau adaugă o fotografie a hainei.',
                  () => next(null),
                ),
                option(
                  Icons.qr_code_scanner,
                  'Scanează codul QR',
                  'Citește linkul sau referința produsului.',
                  scan,
                ),
                option(
                  Icons.sell_outlined,
                  'Fotografiază eticheta',
                  'Cameră sau galerie • citire cu Gemini',
                  label,
                ),
                if (!lookup)
                  TextButton(
                    onPressed: () => setState(reset),
                    child: const Text('Am deja un link sau o referință'),
                  ),
                if (busy) const LinearProgressIndicator(),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      message!,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                if (lookup) ...[
                  TextField(
                    controller: brand,
                    decoration: const InputDecoration(labelText: 'Marcă'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'Referință / SKU / EAN',
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.search),
                    label: const Text('Caută pe Google'),
                    onPressed: () {
                      if (code.text.trim().isEmpty &&
                          brand.text.trim().isEmpty) {
                        setState(() => message = 'Scrie marca sau referința.');
                        return;
                      }
                      open(productSearch(brand.text, code.text));
                    },
                  ),
                  const Text(
                    'Importul citește pagina și fotografia publică. Dacă nu putem identifica produsul, trimitem linkul la Gemini pentru denumire.',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: link,
                    readOnly: busy,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Link produs HTTPS',
                    ),
                    onChanged: (_) => setState(() {
                      page = null;
                      preview = null;
                      if (details != labelData) {
                        details = labelData ?? const ProductDetails();
                        message = null;
                      }
                    }),
                  ),
                  if (productLink(link.text) case final uri?)
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new),
                      label: Text('Deschide ${uri.host}'),
                      onPressed: () => open(uri),
                    ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => extract(),
                    child: const Text('Importă datele din link'),
                  ),
                  const SizedBox(height: 12),
                  if (page != null)
                    Text(
                      page!.details.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  if (preview != null) ...[
                    Image.memory(
                      preview!,
                      height: 200,
                      cacheWidth: 560,
                      errorBuilder: (_, _, _) =>
                          const Text('Imagine indisponibilă'),
                    ),
                    OutlinedButton(
                      onPressed: () => analyzePhoto(),
                      child: const Text('Analizează fotografia produsului'),
                    ),
                  ],
                  const Text(
                    'Analiza trimite imaginea aleasă la Google Gemini. Poți folosi și o captură a produsului fără date personale.',
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => analyzePhoto(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera),
                        label: const Text('Analizează cu camera'),
                      ),
                      TextButton.icon(
                        onPressed: () => analyzePhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Poză sau captură'),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    onPressed: () {
                      if (link.text.trim().isNotEmpty &&
                          productLink(link.text) == null) {
                        setState(
                          () => message = 'Corectează sau șterge linkul.',
                        );
                        return;
                      }
                      next(
                        details.draft(
                          widget.catalog,
                          reference: code.text,
                          brandName: brand.text,
                          url: link.text,
                        ),
                      );
                    },
                    child: const Text('Continuă la formular'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Scanner extends StatefulWidget {
  const _Scanner();
  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final controller = MobileScannerController(
    formats: [
      BarcodeFormat.qrCode,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.code128,
    ],
  );
  bool done = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scanează eticheta')),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Încadrează un singur cod QR sau cod de bare.'),
          ),
          Expanded(
            child: MobileScanner(
              controller: controller,
              errorBuilder: (_, _) => const Center(
                child: Text(
                  'Camera nu este disponibilă. Verifică permisiunile sau introdu codul manual.',
                ),
              ),
              onDetect: (capture) {
                final value = capture.barcodes.firstOrNull?.rawValue;
                if (!mounted || done || value == null || value.isEmpty) return;
                done = true;
                Navigator.pop(context, value);
              },
            ),
          ),
        ],
      ),
    ),
  );
}
