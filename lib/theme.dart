import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان مأخوذة من نسخة الويب (طابع داكن رسمي أكاديمي).
class AppColors {
  static const bg = Color(0xFF0F1B2D);
  static const surface = Color(0xFF16243A);
  static const surface2 = Color(0xFF1D2E48);
  static const line = Color(0xFF2A3C5A);
  static const ink = Color(0xFFE8ECF1);
  static const inkDim = Color(0xFF9FB0C7);
  static const gold = Color(0xFFC9A227);
  static const goldDim = Color(0xFF8C7020);
  static const ok = Color(0xFF3FA34D);
  static const alert = Color(0xFFD64545);
  static const alertDim = Color(0xFF4A2228);
  static const alertText = Color(0xFFF19B9B);
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: Color(0xFF1B1203),
      secondary: AppColors.gold,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      error: AppColors.alert,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.gold.withValues(alpha: 0.18),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppColors.gold : AppColors.inkDim,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected) ? AppColors.gold : AppColors.inkDim,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: const TextStyle(color: AppColors.inkDim),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.gold),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.gold,
        foregroundColor: const Color(0xFF1B1203),
        minimumSize: const Size.fromHeight(48),
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.inkDim,
        side: const BorderSide(color: AppColors.line),
        minimumSize: const Size.fromHeight(46),
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    dividerColor: AppColors.line,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// بطاقة سطحية بنفس شكل `.scan-card` و `.stat` في نسخة الويب.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.borderColor});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? AppColors.line),
      ),
      child: child,
    );
  }
}
