import 'package:material_ui/material_ui.dart';

import '../data/wardrobe_repository.dart';
import '../database/database_helper.dart';
import '../logic/question_verification.dart';
import '../services/wardrobe_analysis.dart';
import '../theme/app_theme.dart';
import 'evaluation_result_screen.dart';

class QuestionnaireScreen extends StatefulWidget {
  final Garment candidate;
  final DatabaseHelper database;
  final Analysis? analysis;

  const QuestionnaireScreen({
    super.key,
    required this.candidate,
    required this.database,
    this.analysis,
  });

  @override
  State<QuestionnaireScreen> createState() => _QuestionnaireScreenState();
}

class _QuestionnaireScreenState extends State<QuestionnaireScreen> {
  int _currentIndex = 0;
  final Map<String, bool> _answers = {};

  DecisionQuestion get _currentQuestion => decisionQuestions[_currentIndex];
  bool get _isLastQuestion => _currentIndex == decisionQuestions.length - 1;
  bool? get _currentAnswer => _answers[_currentQuestion.id];

  String? _contextHintFor(DecisionQuestion question) {
    final analysis = widget.analysis;
    if (analysis == null) return null;
    if (question.id == 'Q4' && analysis.similar.isNotEmpty) {
      return 'Din analiza garderobei: ai ${analysis.similar.length} '
          '${analysis.similar.length == 1 ? 'articol similar' : 'articole similare'} '
          '(până la ${analysis.similar.first.score}%).';
    }
    if (question.id == 'Q3' && analysis.compatible.isNotEmpty) {
      return 'Din analiza garderobei: se asortează cu ${analysis.compatible.length} '
          '${analysis.compatible.length == 1 ? 'piesă' : 'piese'} '
          '(până la ${analysis.compatible.first.score}%).';
    }
    return null;
  }

  void _selectAnswer(bool value) {
    setState(() {
      _answers[_currentQuestion.id] = value;
    });
  }

  void _goNext() {
    if (_currentAnswer == null) return;
    if (!_isLastQuestion) {
      setState(() => _currentIndex++);
      return;
    }

    final result = evaluate(_answers);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EvaluationResultScreen(
          candidate: widget.candidate,
          result: result,
          answers: Map<String, bool>.unmodifiable(_answers),
          database: widget.database,
          analysis: widget.analysis,
        ),
      ),
    );
  }

  void _goBack() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final question = _currentQuestion;
    final total = decisionQuestions.length;
    final progress = (_currentIndex + 1) / total;
    final hint = _contextHintFor(question);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Chestionar decizional'),
        leading: IconButton(
          tooltip: 'Înapoi',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _goBack,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Articol evaluat + progres
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          widget.candidate.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Întrebarea ${_currentIndex + 1}/$total',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: AppColors.powderPink,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.mutedLilac),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x0D1A1A1A),
                                  blurRadius: 16,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.powderPink,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        question.id,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    if (question.isEliminatory)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.verdictWaitBg,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: const Text(
                                          'Criteriu decisiv',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.verdictWait,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  question.text,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    height: 1.35,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                if (hint != null) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.powderPink,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.mutedLilac,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            hint,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _AnswerCard(
                                  label: 'Da',
                                  icon: Icons.check_circle_outline_rounded,
                                  selected: _currentAnswer == true,
                                  onTap: () => _selectAnswer(true),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _AnswerCard(
                                  label: 'Nu',
                                  icon: Icons.highlight_off_rounded,
                                  selected: _currentAnswer == false,
                                  onTap: () => _selectAnswer(false),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _currentAnswer == null ? null : _goNext,
                    child: Text(
                      _isLastQuestion ? 'Vezi verdictul' : 'Continuă',
                    ),
                  ),
                  if (_currentIndex > 0) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _goBack,
                      child: const Text('Întrebarea anterioară'),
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
}

class _AnswerCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _AnswerCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.mutedLilac,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 30,
              color: selected ? Colors.white : AppColors.primary,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
