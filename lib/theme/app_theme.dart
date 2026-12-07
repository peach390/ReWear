 import 'package:material_ui/material_ui.dart';

    class AppColors {
      // Paleta principală — Muted Fairytopia pe fundal alb
      static const Color background = Color(0xFFFFFFFF);    // Fundal alb pur (se îmbină cu logo-ul)
      static const Color primary = Color(0xFF9C6B7A);       // Roz-maroniu / dusty mauve (butoane, accente)
      static const Color powderPink = Color(0xFFF8ECF2);    // Roz pudrat deschis (carduri, badge-uri)
      static const Color mutedLilac = Color(0xFFE3D3E8);    // Lavandă muted (borduri, detalii fine)
      static const Color softRose = Color(0xFFE4BFCF);      // Roz pudrat mediu
      static const Color surface = Color(0xFFFFFCFE);       // Alb cu tentă foarte discretă roz-lila
      static const Color historyBg = Color(0xFFF2EAE4);     // Maro foarte deschis / latte cald (ecran istoric)
      static const Color warmBorder = Color(0xFFE4D6CE);    // Bordură maro-roz subtilă
      static const Color textPrimary = Color(0xFF1A1A1A);   // Scris negru curat
      static const Color textSecondary = Color(0xFF645862); // Gri-prună discret pentru subtitluri

      // Verdicte — turcoaz închis / mov închis / albastru închis (muted)
      static const Color verdictBuy = Color(0xFF1F6F78);     // Turcoaz închis (Ia-l!)
      static const Color verdictBuyBg = Color(0xFFE7F4F5);   // Fundal turcoaz pal

      static const Color verdictWait = Color(0xFF6B4E7A);    // Mov închis muted (Mai gândește-te)
      static const Color verdictWaitBg = Color(0xFFF3EDF7);  // Fundal lila pal

      static const Color verdictSkip = Color(0xFF2E4A70);    // Albastru închis muted (Nu cumpăra)
      static const Color verdictSkipBg = Color(0xFFECF1F8);  // Fundal albastru pal
    }

    class AppTheme {
      static ThemeData get lightTheme {
        return ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primary,
            primary: AppColors.primary,
            secondary: AppColors.mutedLilac,
            surface: AppColors.background,
          ),
          scaffoldBackgroundColor: AppColors.background,
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            centerTitle: true,
            titleTextStyle: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 54),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              backgroundColor: AppColors.powderPink,
              minimumSize: const Size(double.infinity, 54),
              side: const BorderSide(color: AppColors.softRose, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: AppColors.powderPink,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.mutedLilac),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.mutedLilac),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
            ),
          ),
        );
      }
    }