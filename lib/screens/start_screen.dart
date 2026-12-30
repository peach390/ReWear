import 'analysis_screen.dart';
import '../database/database_helper.dart';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'history_screen.dart';
import 'wardrobe_screen.dart';

class StartScreen extends StatelessWidget {
  final DatabaseHelper database;
  final Future<void> Function() signOut;
  const StartScreen({super.key, required this.database, required this.signOut});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: 'Deconectare',
                              icon: const Icon(Icons.logout),
                              onPressed: () async {
                                try {
                                  await signOut();
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Deconectarea a eșuat. Încearcă din nou.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          const Spacer(),
                          // Logo-ul tău (se îmbină direct cu fundalul alb)
                          Image.asset(
                            'assets/images/logo.jpg',
                            width: 240,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Răspunde la 6 întrebări rapide și află dacă articolul chiar merită cumpărat.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 24),
                          // Mic badge în stil muted Fairytopia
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
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Shopping conștient & sustenabil',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 2),
                          // Butonul principal
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      EvaluationScreen(database: database),
                                ),
                              );
                            },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Evaluează un articol'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    WardrobeScreen(database: database),
                              ),
                            ),
                            icon: const Icon(Icons.checkroom_rounded),
                            label: const Text('Garderoba mea'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      HistoryScreen(database: database),
                                ),
                              );
                            },
                            icon: const Icon(Icons.bookmark_border_rounded),
                            label: const Text('Articole salvate / Istoric'),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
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
}
