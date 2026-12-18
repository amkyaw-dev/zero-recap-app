import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF07080A);
  static const bgSoft = Color(0xFF0C0E12);
  static const panel = Color(0xFF111317);
  static const panelHi = Color(0xFF161A20);
  static const line = Color(0xFF232830);
  static const lineSoft = Color(0xFF1A1E25);
  static const text = Color(0xFFF4ECDD);
  static const textDim = Color(0xFFBDB7AA);
  static const textFaint = Color(0xFF7C8089);
  static const accent = Color(0xFFFF5C35);
  static const accentHi = Color(0xFFFF7A57);
  static const accentInk = Color(0xFF1A0D07);
  static const ink = Color(0xFF05060A);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.accent,
    onPrimary: AppColors.accentInk,
    secondary: AppColors.accentHi,
    onSecondary: AppColors.accentInk,
    surface: AppColors.panel,
    onSurface: AppColors.text,
    error: Color(0xFFFF6B6B),
    onError: Colors.white,
    outline: AppColors.line,
  );

  final baseText =
      Typography.material2021(platform: TargetPlatform.android).white.apply(
            fontFamily: 'InstrumentSans',
            bodyColor: AppColors.text,
            displayColor: AppColors.text,
          );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: AppColors.bg,
    fontFamily: 'InstrumentSans',
    fontFamilyFallback: const ['NotoSansMyanmar'],
    textTheme: baseText.copyWith(
      displayLarge: baseText.displayLarge?.copyWith(
          fontFamily: 'Fraunces',
          fontWeight: FontWeight.w500,
          color: AppColors.text),
      displayMedium: baseText.displayMedium?.copyWith(
          fontFamily: 'Fraunces',
          fontWeight: FontWeight.w500,
          color: AppColors.text),
      displaySmall: baseText.displaySmall?.copyWith(
          fontFamily: 'Fraunces',
          fontWeight: FontWeight.w500,
          color: AppColors.text),
      headlineMedium: baseText.headlineMedium?.copyWith(
          fontFamily: 'Fraunces',
          fontWeight: FontWeight.w500,
          color: AppColors.text),
      headlineSmall: baseText.headlineSmall?.copyWith(
          fontFamily: 'Fraunces',
          fontWeight: FontWeight.w500,
          color: AppColors.text),
      titleLarge: baseText.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium:
          baseText.bodyMedium?.copyWith(color: AppColors.textDim, height: 1.5),
      bodySmall: baseText.bodySmall
          ?.copyWith(color: AppColors.textFaint, height: 1.45),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.bgSoft,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      indicatorColor: AppColors.accent.withOpacity(0.18),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 22,
          color: states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.textFaint,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'InstrumentSans',
          fontFamilyFallback: const ['NotoSansMyanmar'],
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppColors.text
              : AppColors.textFaint,
        ),
      ),
    ),
    dividerTheme:
        const DividerThemeData(color: AppColors.lineSoft, thickness: 1),
    cardTheme: CardThemeData(
      color: AppColors.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.lineSoft),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0B0D11),
      hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
      labelStyle: const TextStyle(color: AppColors.textDim, fontSize: 12.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.3),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.accent,
      inactiveTrackColor: AppColors.line,
      thumbColor: AppColors.accentHi,
      overlayColor: AppColors.accent.withOpacity(0.16),
      trackHeight: 3,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.accentInk
              : AppColors.textFaint),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.line),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.panelHi,
      selectedColor: AppColors.accent.withOpacity(0.2),
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: const TextStyle(
        fontFamily: 'InstrumentSans',
        fontFamilyFallback: ['NotoSansMyanmar'],
        fontWeight: FontWeight.w600,
        fontSize: 12,
        color: AppColors.text,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF1C2027),
      contentTextStyle:
          const TextStyle(color: AppColors.text, fontFamily: 'InstrumentSans'),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.accentInk,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontFamilyFallback: ['NotoSansMyanmar'],
            fontWeight: FontWeight.w700,
            fontSize: 13.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        textStyle: const TextStyle(
            fontFamily: 'InstrumentSans',
            fontFamilyFallback: ['NotoSansMyanmar'],
            fontWeight: FontWeight.w600,
            fontSize: 13),
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}

class MonoLabel extends StatelessWidget {
  final String text;
  final Color? color;
  final double size;
  final bool ellipsize;
  const MonoLabel(this.text,
      {super.key, this.color, this.size = 10.5, this.ellipsize = false});

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return Text(
      lang == 'my' ? text : text.toUpperCase(),
      overflow: ellipsize ? TextOverflow.ellipsis : null,
      maxLines: ellipsize ? 1 : null,
      style: TextStyle(
        fontFamily: 'PlexMono',
        fontSize: size,
        letterSpacing: lang == 'my' ? 0.2 : 1.4,
        color: color ?? AppColors.textFaint,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: MonoLabel(text)),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color? color;
  const Pill(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.panelHi,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'PlexMono',
          fontSize: 10,
          color: color ?? AppColors.textDim,
        ),
      ),
    );
  }
}

class ColorDot extends StatelessWidget {
  final Color color;
  final double size;
  const ColorDot(this.color, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24),
      ),
    );
  }
}
