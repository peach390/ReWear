import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../data/history_repository.dart';
import '../data/wardrobe_repository.dart';
import '../database/database_helper.dart';
import '../logic/question_verification.dart';
import '../services/wardrobe_analysis.dart';
import '../theme/app_theme.dart';
import '../widgets/verdict_style.dart';
import 'history_screen.dart';

class EvaluationResultScreen extends StatefulWidget {
  final Garment candidate;
  final EvaluationResult result;
  final Map<String, bool> answers;
  final DatabaseHelper database;
  final Analysis? analysis;

  const EvaluationResultScreen({
    super.key,
    required this.candidate,
    required this.result,
    required this.answers,
    required this.database,
    this.analysis,
  });

  @override
  State<EvaluationResultScreen> createState() => _EvaluationResultScreenState();
}

class _EvaluationResultScreenState extends State<EvaluationResultScreen> {
  bool _saving = false;
  bool _saved = false;

  Future<void> _saveToHistory() async {
    if (_saving || _saved) return;
    setState(() => _saving = true);
    try {
      final wardrobeRepo = WardrobeRepository(widget.database);
      await wardrobeRepo.save(widget.candidate, addToWardrobe: false);

      final db = await widget.database.database;
      final numericAnswers = <int, bool>{};
      for (final entry in decisionQuestions.indexed) {
        final questionId = entry.$1 + 1;
        final question = entry.$2;
        await db.insert(
          'questions',
          {'id': questionId, 'prompt': question.text},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        final answer = widget.answers[question.id];
        if (answer != null) {
          numericAnswers[questionId] = answer;
        }
      }

      final analysis = widget.analysis;
      final double? similarity =
          analysis != null && analysis.similar.isNotEmpty
          ? analysis.similar.first.score.toDouble()
          : null;
      final double? compatibility =
          analysis != null && analysis.compatible.isNotEmpty
          ? analysis.compatible.first.score.toDouble()
          : null;

      final historyRepo = HistoryRepository(widget.database);
      await historyRepo.save(
        itemId: widget.candidate.id,
        verdict: Verdict.values.byName(widget.result.type.name),
        score: widget.result.score,
        similarity: similarity,
        compatibility: compatibility,
        answers: numericAnswers,
      );

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('„${widget.candidate.name}” a fost salvat în istoric.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nu am putut salva evaluarea. Încearcă din nou.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final style = VerdictStyle.fromType(result.type);
    final priceCents = widget.candidate.priceCents;

    return Scaffold(
      backgroundColor: AppColors.historyBg,
      appBar: AppBar(
        backgroundColor: AppColors.historyBg,
        foregroundColor: AppColors.textPrimary,
        title: const Text('Verdictul tău'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                // Card principal cu verdictul
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: style.color.withAlpha(70)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D1A1A1A),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: style.backgroundColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: style.color.withAlpha(70)),
                        ),
                        child: Icon(style.icon, size: 38, color: style.color),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: style.backgroundColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              style.shortLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: style.color,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.powderPink,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.mutedLilac),
                            ),
                            child: Text(
                              'Scor: ${result.score}/${result.maxScore}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        result.verdict,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: style.color,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        priceCents != null && priceCents > 0
                            ? '${widget.candidate.name} • ${(priceCents / 100).toStringAsFixed(2)} ${widget.candidate.currency}'
                            : widget.candidate.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (result.isEliminated) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.verdictSkipBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.verdictSkip.withAlpha(70),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 20,
                          color: AppColors.verdictSkip,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Criteriu eliminatoriu activat: bugetul nu ar trebui afectat de această achiziție, indiferent de scorul celorlalte întrebări.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: AppColors.verdictSkip,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                // Card motive / explicații
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.warmBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'De ce ai primit acest verdict?',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (result.reasons.isEmpty)
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: AppColors.verdictBuy,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Toate cele 6 criterii sunt favorabile pentru această achiziție.',
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.45,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        for (final reason in result.reasons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 7,
                                  color: style.color,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    reason,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: _saving || _saved ? null : _saveToHistory,
                  icon: Icon(
                    _saved
                        ? Icons.check_rounded
                        : Icons.bookmark_add_outlined,
                  ),
                  label: Text(
                    _saving
                        ? 'Se salvează…'
                        : _saved
                        ? 'Salvat în istoric'
                        : 'Salvează în istoric',
                  ),
                ),
                if (_saved) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              HistoryScreen(database: widget.database),
                        ),
                      );
                    },
                    icon: const Icon(Icons.bookmark_border_rounded),
                    label: const Text('Vezi articolele salvate'),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Înapoi la început'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
