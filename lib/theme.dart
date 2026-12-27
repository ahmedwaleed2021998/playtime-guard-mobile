import 'package:flutter/material.dart';

/// Warm, sunset-inspired palette for Playtime Guard.
class AppColors {
  AppColors._();

  static const Color cream = Color(0xFFFFF8F0);
  static const Color creamDeep = Color(0xFFFFE9D2);
  static const Color peach = Color(0xFFFFD9B8);
  static const Color surface = Color(0xFFFFFDF9);
  static const Color terracotta = Color(0xFFC2410C);
  static const Color terracottaDark = Color(0xFF9A3412);
  static const Color terracottaDeep = Color(0xFF7C2D12);
  static const Color ember = Color(0xFFE85D1F);
  static const Color amber = Color(0xFFF59E0B);
  static const Color honey = Color(0xFFFBBF24);
  static const Color honeySoft = Color(0xFFFDE68A);
  static const Color espresso = Color(0xFF3B2318);
  static const Color cocoa = Color(0xFF6D4C41);
  static const Color latte = Color(0xFF9C7A6B);
  static const Color border = Color(0xFFF1D9C2);
  static const Color danger = Color(0xFFB3261E);
  static const Color dangerSoft = Color(0xFFFBE3DF);
  static const Color olive = Color(0xFF4D7C0F);
  static const Color oliveSoft = Color(0xFFECFCCB);
}

ThemeData buildAppTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AppColors.terracotta,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.terracotta,
    onPrimary: Colors.white,
    secondary: AppColors.amber,
    onSecondary: AppColors.espresso,
    surface: AppColors.surface,
    onSurface: AppColors.espresso,
    error: AppColors.danger,
    onError: Colors.white,
  );

  final TextTheme textTheme = ThemeData.light().textTheme.apply(
        fontFamily: 'Tajawal',
        bodyColor: AppColors.espresso,
        displayColor: AppColors.espresso,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: AppColors.cream,
    textTheme: textTheme,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.espresso,
      contentTextStyle: const TextStyle(
        fontFamily: 'Tajawal',
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.terracotta,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.terracotta.withValues(alpha: 0.35),
        disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.terracottaDark,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        side: const BorderSide(color: AppColors.peach, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.terracottaDark,
        textStyle: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(
        fontFamily: 'Tajawal',
        color: AppColors.latte,
        fontWeight: FontWeight.w400,
      ),
      labelStyle: const TextStyle(
        fontFamily: 'Tajawal',
        color: AppColors.cocoa,
        fontWeight: FontWeight.w500,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.terracotta, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.8),
      ),
    ),
  );
}

/// Soft, warm page background used across screens.
class WarmBackground extends StatelessWidget {
  const WarmBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.cream, AppColors.creamDeep],
        ),
      ),
      child: Stack(
        children: [
          // Decorative warm glows.
          Positioned(
            top: -110,
            left: -90,
            child: _Glow(color: AppColors.honey.withValues(alpha: 0.32), size: 300),
          ),
          Positioned(
            top: 80,
            right: -120,
            child: _Glow(color: AppColors.ember.withValues(alpha: 0.16), size: 280),
          ),
          Positioned(
            bottom: -140,
            left: -70,
            child: _Glow(color: AppColors.peach.withValues(alpha: 0.55), size: 340),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// Rounded frosted card with warm border and soft shadow.
class WarmCard extends StatelessWidget {
  const WarmCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = EdgeInsets.zero,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.radius = 26,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.terracottaDeep.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return content;
  }
}
