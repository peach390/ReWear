import 'package:material_ui/material_ui.dart';
import '../logic/question_verification.dart';
import '../theme/app_theme.dart';

class VerdictStyle {
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String shortLabel;
  final String category; // 'buy', 'wait', 'skip'

  const VerdictStyle({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.shortLabel,
    required this.category,
  });

  /// Alege stilul direct după DecisionType (fără verificări fragile pe text).
  static VerdictStyle fromType(DecisionType type) {
    switch (type) {
      case DecisionType.buy:
        return const VerdictStyle(
          icon: Icons.check_circle_rounded,
          color: AppColors.verdictBuy, // Turcoaz închis
          backgroundColor: AppColors.verdictBuyBg,
          shortLabel: 'Merită',
          category: 'buy',
        );
      case DecisionType.wait:
        return const VerdictStyle(
          icon: Icons.schedule_rounded,
          color: AppColors.verdictWait, // Mov închis
          backgroundColor: AppColors.verdictWaitBg,
          shortLabel: '30 zile',
          category: 'wait',
        );
      case DecisionType.skip:
        return const VerdictStyle(
          icon: Icons.cancel_rounded,
          color: AppColors.verdictSkip, // Albastru închis
          backgroundColor: AppColors.verdictSkipBg,
          shortLabel: 'Nu cumpăra',
          category: 'skip',
        );
    }
  }

  static VerdictStyle fromVerdict(String verdict) {
    final normalized = verdict.trim().toLowerCase();
    if (normalized == 'buy' ||
        normalized.startsWith('ia-l') ||
        normalized.startsWith('merită')) {
      return fromType(DecisionType.buy);
    }
    if (normalized == 'wait' ||
        normalized.startsWith('mai gândește-te') ||
        normalized.startsWith('mai gandeste-te')) {
      return fromType(DecisionType.wait);
    }
    return fromType(DecisionType.skip);
  }
}
