import 'package:material_ui/material_ui.dart';

import '../data/history_repository.dart';
import '../database/database_helper.dart';
import '../models/clothing_item.dart';
import '../theme/app_theme.dart';
import '../widgets/verdict_style.dart';

class HistoryScreen extends StatefulWidget {
  final DatabaseHelper database;
  const HistoryScreen({super.key, required this.database});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final _repository = HistoryRepository(widget.database);
  late Future<List<HistoryEntry>> _entries = _repository.getAll();

  Future<void> _delete(HistoryEntry entry) async {
    try {
      await _repository.delete(entry.evaluationId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Ștergerea a eșuat.')));
      }
      return;
    }
    if (!mounted) return;
    setState(() => _entries = _repository.getAll());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('„${entry.item.name}” a fost șters din istoric.')),
    );
  }

  String _selectedFilter = 'all'; // 'all', 'buy', 'wait', 'skip'

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.historyBg,
      appBar: AppBar(
        backgroundColor: AppColors.historyBg,
        foregroundColor: AppColors.textPrimary,
        title: const Text('Articole salvate'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FutureBuilder<List<HistoryEntry>>(
              future: _entries,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _entries = _repository.getAll()),
                      child: const Text(
                        'Istoricul nu s-a încărcat. Reîncearcă',
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final allItems = snapshot.requireData;
                if (allItems.isEmpty) {
                  return _buildEmptyState();
                }

                final filteredItems = _selectedFilter == 'all'
                    ? allItems
                    : allItems
                          .where(
                            (item) =>
                                VerdictStyle.fromVerdict(item.item.verdict)
                                    .category ==
                                _selectedFilter,
                          )
                          .toList();

                return Column(
                  children: [
                    // Header compact în stilul ecranului de pornire
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.powderPink,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.mutedLilac),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '${allItems.length} articole evaluate în garderoba ta',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Filtre rapide pe verdicte
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _FilterPill(
                                  label: 'Toate',
                                  isSelected: _selectedFilter == 'all',
                                  activeColor: AppColors.primary,
                                  onTap: () =>
                                      setState(() => _selectedFilter = 'all'),
                                ),
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: 'Merită',
                                  isSelected: _selectedFilter == 'buy',
                                  activeColor: AppColors.verdictBuy,
                                  onTap: () =>
                                      setState(() => _selectedFilter = 'buy'),
                                ),
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: '30 zile',
                                  isSelected: _selectedFilter == 'wait',
                                  activeColor: AppColors.verdictWait,
                                  onTap: () =>
                                      setState(() => _selectedFilter = 'wait'),
                                ),
                                const SizedBox(width: 8),
                                _FilterPill(
                                  label: 'Nu cumpăra',
                                  isSelected: _selectedFilter == 'skip',
                                  activeColor: AppColors.verdictSkip,
                                  onTap: () =>
                                      setState(() => _selectedFilter = 'skip'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Lista de carduri
                    Expanded(
                      child: filteredItems.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Nu există articole în această categorie.',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              itemCount: filteredItems.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (context, index) {
                                final entry = filteredItems[index];
                                final item = entry.item;
                                return _ArticleCard(
                                  item: item,
                                  formattedDate: _formatDate(item.date),
                                  onDelete: () => _delete(entry),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.powderPink,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.mutedLilac),
            ),
            child: const Icon(
              Icons.bookmark_border_rounded,
              size: 42,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Nu ai articole salvate încă',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'După ce evaluezi un articol în chestionar, îl poți salva aici ca să îți urmărești deciziile.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.warmBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  final ClothingItem item;
  final String formattedDate;
  final VoidCallback onDelete;

  const _ArticleCard({
    required this.item,
    required this.formattedDate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final style = VerdictStyle.fromVerdict(item.verdict);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.warmBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1A1A1A),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Miniatură articol (pregătită pentru pozele Persoanei 3)
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: style.backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: style.color.withAlpha(55)),
                ),
                child: Icon(
                  Icons.checkroom_rounded,
                  color: style.color,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.price > 0 ? '${item.price.toStringAsFixed(2)} ${item.currency}' : 'Preț nespecificat'} • $formattedDate',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Șterge articolul',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.textSecondary,
                  size: 21,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Badge verdict în culorile turcoaz închis / mov închis / albastru închis
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: style.backgroundColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: style.color.withAlpha(50)),
            ),
            child: Row(
              children: [
                Icon(style.icon, size: 18, color: style.color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.verdict,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: style.color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${item.score}/6',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: style.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (item.link != null && item.link!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.link_rounded,
                  size: 15,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.link!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
