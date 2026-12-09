import 'package:material_ui/material_ui.dart';

/// LevelUp renk ve yazı sistemi. Tasarım kanvasındaki değerlerle birebir.
class C {
  // Gündüz (ana uygulama)
  static const bg = Color(0xFFF2F3EF);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFDADCD5);
  static const lineSoft = Color(0xFFECEDE8);
  static const tray = Color(0xFFE4E6E0);
  static const ink = Color(0xFF15171A);
  static const ink2 = Color(0xFF43474D);
  static const muted = Color(0xFF5C6066);
  static const lift = Color(0xFF2850F0);
  static const liftDeep = Color(0xFF1A3BC4);
  static const liftTint = Color(0xFFE3E9FE);
  static const amber = Color(0xFFF2A20C);
  static const danger = Color(0xFFD9472B);
  static const inkPanel = Color(0xFF23272D);
  static const inkLine = Color(0xFF3A3F46);
  static const inkMuted = Color(0xFFB4B8BE);

  // Gece (odak uçuşu)
  static const night = Color(0xFF0D1420);
  static const nightPanel = Color(0xFF111A29);
  static const nightLine = Color(0xFF1B2638);
  static const nightLand = Color(0xFF162133);
  static const nightCoast = Color(0xFF24324A);
  static const nightText = Color(0xFFEEF1F6);
  static const nightMuted = Color(0xFFB4BCC8);
  static const route = Color(0xFF8FA6FF);
  static const gold = Color(0xFFF2C14E);
  static const warn = Color(0xFFFF9C8A);
}

const kFont = 'Bricolage';

/// Değişken yazı tipinin ağırlık eksenini gerçekten kullanan stil.
TextStyle t(double size, {double w = 400, Color color = C.ink, double? h, double? ls, bool tabular = false}) {
  return TextStyle(
    fontFamily: kFont,
    fontSize: size,
    height: h,
    letterSpacing: ls,
    color: color,
    fontWeight: FontWeight.values[((w / 100).round() - 1).clamp(0, 8)],
    fontVariations: [FontVariation('wght', w), FontVariation('opsz', size.clamp(12, 96))],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    scaffoldBackgroundColor: C.bg,
    // Seed'den gelen lavanta yüzeyleri (seçiciler, menüler) kâğıt tonlarıyla değiştir.
    colorScheme: ColorScheme.fromSeed(seedColor: C.lift, primary: C.lift, surface: C.surface, brightness: Brightness.light).copyWith(
      onSurface: C.ink,
      onSurfaceVariant: C.ink2,
      surfaceContainerLowest: C.surface,
      surfaceContainerLow: C.surface,
      surfaceContainer: C.bg,
      surfaceContainerHigh: C.bg,
      surfaceContainerHighest: C.tray,
      primaryContainer: C.liftTint,
      onPrimaryContainer: C.liftDeep,
      secondaryContainer: C.liftTint,
      onSecondaryContainer: C.liftDeep,
      outline: C.line,
      outlineVariant: C.lineSoft,
      surfaceTint: Colors.transparent,
    ),
    splashFactory: NoSplash.splashFactory,
    focusColor: C.liftTint,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: kFont, bodyColor: C.ink, displayColor: C.ink),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: const BorderSide(color: C.line, width: 1.6),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.lift : C.surface),
    ),
    dialogTheme: DialogThemeData(backgroundColor: C.bg, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      headerBackgroundColor: C.ink,
      headerForegroundColor: C.bg,
      todayBorder: const BorderSide(color: C.lift, width: 1.5),
      todayForegroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : C.lift),
      dayBackgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.lift : null),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: C.ink),
      confirmButtonStyle: TextButton.styleFrom(foregroundColor: C.lift),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: C.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      dialBackgroundColor: C.surface,
      dialHandColor: C.lift,
      hourMinuteColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? C.liftTint : C.surface),
      hourMinuteTextColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? C.liftDeep : C.ink),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: C.ink),
      confirmButtonStyle: TextButton.styleFrom(foregroundColor: C.lift),
    ),
    popupMenuTheme: PopupMenuThemeData(color: C.surface, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: C.line))),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? C.lineSoft : s.contains(WidgetState.selected) ? C.lift : C.line),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: t(13, color: C.bg),
      decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(6)),
    ),
  );
}
