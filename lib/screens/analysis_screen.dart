import 'product_entry.dart';

import 'package:material_ui/material_ui.dart';

import '../data/wardrobe_catalog.dart';
import '../data/wardrobe_repository.dart';
import '../database/database_helper.dart';
import '../services/wardrobe_analysis.dart';
import '../theme/app_theme.dart';
import 'garment_form.dart';
import 'questionnaire_screen.dart';

class EvaluationScreen extends StatefulWidget {
  final DatabaseHelper database;
  const EvaluationScreen({super.key, required this.database});
  @override
  State<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends State<EvaluationScreen> {
  late final repo = WardrobeRepository(widget.database);
  late Future<WardrobeCatalog> loading = WardrobeCatalog.load(widget.database);

  @override
  Widget build(BuildContext context) => FutureBuilder<WardrobeCatalog>(
    future: loading,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: TextButton(
              onPressed: () => setState(
                () => loading = WardrobeCatalog.load(widget.database),
              ),
              child: const Text('Catalogul nu s-a încărcat. Reîncearcă'),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final catalog = snapshot.requireData;
      return ProductEntry(
        title: 'Evaluează un articol',
        catalog: catalog,
        form: (draft) => GarmentForm(
          draft: draft,
          catalog: catalog,
          repository: repo,
          onEvaluate: (candidate) async {
            final engine = await WardrobeAnalysis.load(
              await widget.database.database,
            );
            final items = await repo.getAll();
            final result = engine.compare(candidate, items);
            if (!context.mounted) return;
            await Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => AnalysisScreen(
                  name: candidate.name,
                  catalog: catalog,
                  result: result,
                  total: items.length,
                  candidate: candidate,
                  database: widget.database,
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

class AnalysisScreen extends StatelessWidget {
  final String name;
  final WardrobeCatalog catalog;
  final Analysis result;
  final int total;
  final Garment? candidate;
  final DatabaseHelper? database;
  const AnalysisScreen({
    super.key,
    required this.name,
    required this.catalog,
    required this.result,
    required this.total,
    this.candidate,
    this.database,
  });

  Widget matchCard(MatchResult match, Color color) {
    const placeholder = Icon(
      Icons.checkroom_rounded,
      color: AppColors.primary,
      size: 32,
    );
    final images = match.item.images;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 62,
                height: 82,
                child: ColoredBox(
                  color: AppColors.powderPink,
                  child: images.isEmpty
                      ? placeholder
                      : Image.file(
                          catalog.photo(images.first),
                          fit: BoxFit.cover,
                          cacheWidth: 200,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    match.item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    '${match.score}%',
                    style: TextStyle(
                      color: color,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (match.reasons.isNotEmpty) Text(match.reasons.join(' · ')),
                  const SizedBox(height: 6),
                  Text(
                    'Date disponibile: ${match.coverage}%',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final similar = result.similar;
    final compatible = result.compatible;
    return Scaffold(
      backgroundColor: AppColors.historyBg,
      appBar: AppBar(title: const Text('Analiza garderobei')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(name, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                if (total == 0)
                  const Text(
                    'Garderoba ta este goală. Adaugă mai întâi hainele pe care le ai deja, apoi revino pentru comparație.',
                  )
                else ...[
                  Text('Articole în garderobă: $total'),
                  if (result.missingDetails > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Detalii insuficiente pentru ${result.missingDetails} din $total. Completează culoarea și stilul la ambele articole.',
                      ),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    'Ai deja ceva asemănător? (${similar.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (similar.isEmpty)
                    const Text('Nicio piesă cu similaritate de cel puțin 60%.'),
                  for (final item in similar)
                    matchCard(item, AppColors.verdictWait),
                  const SizedBox(height: 22),
                  Text(
                    'Cu ce îl poți purta? (${compatible.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (compatible.isEmpty)
                    const Text('Nicio combinație cu un scor de cel puțin 70%.'),
                  for (final item in compatible)
                    matchCard(item, AppColors.verdictBuy),
                  const SizedBox(height: 18),
                  const Text(
                    'Scorurile sunt orientative. Comparăm doar caracteristicile cunoscute la ambele piese, dacă acestea reprezintă cel puțin 50% din ponderi. Un scor mare cu puține date e mai puțin concludent.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 22),
                if (candidate != null && database != null) ...[
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QuestionnaireScreen(
                            candidate: candidate!,
                            database: database!,
                            analysis: result,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.quiz_outlined),
                    label: const Text('Continuă spre chestionar (6 întrebări)'),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Modifică detaliile'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
