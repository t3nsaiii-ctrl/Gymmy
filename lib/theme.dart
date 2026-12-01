import 'package:material_ui/material_ui.dart';

/// "Plates & chalk" design tokens.
/// Base = rubber gym floor graphite; text = chalk; accents = Olympic bumper
/// plate colours, each used with a fixed meaning across the app.
class C {
  static const floor = Color(0xFF181B1F); // app background
  static const mat = Color(0xFF21262B); // primary surface
  static const steel = Color(0xFF2C3238); // raised surface / inputs
  static const rim = Color(0xFF3A4249); // borders
  static const chalk = Color(0xFFEDEFEA); // main text
  static const dust = Color(0xFF98A2AA); // secondary text

  static const red = Color(
    0xFFE5383B,
  ); // 25 kg — main lifts, program, primary action
  static const blue = Color(0xFF3A7BEA); // 20 kg — supersets/circuits, free log
  static const yellow = Color(0xFFF4C430); // 15 kg — prehab/core, body weight
  static const green = Color(0xFF2FB36A); // 10 kg — conditioning, photos, "go"

  /// Colour for a program group by its name.
  static Color group(String name) {
    final n = name.toLowerCase();
    if (n.startsWith('exercise')) return red;
    if (n.startsWith('superset') || n.startsWith('circuit')) return blue;
    if (n.startsWith('prehab') || n.startsWith('core')) return yellow;
    return green; // conditioning / warmup
  }
}

const display = 'BarlowCondensed';
const body = 'Barlow';

/// Big stamped numerals (timer, weights).
TextStyle numeral(
  double size, {
  Color color = C.chalk,
  FontWeight w = FontWeight.w700,
}) => TextStyle(
  fontFamily: display,
  fontSize: size,
  fontWeight: w,
  color: color,
  height: 1.0,
  fontFeatures: const [FontFeature.tabularFigures()],
);

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: C.red,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFF4A1C1E),
    onPrimaryContainer: C.chalk,
    secondary: C.blue,
    onSecondary: Colors.white,
    tertiary: C.yellow,
    onTertiary: Color(0xFF231C00),
    tertiaryContainer: Color(0xFF3B3218),
    onTertiaryContainer: C.chalk,
    error: Color(0xFFFF6B6B),
    onError: Colors.black,
    surface: C.floor,
    onSurface: C.chalk,
    onSurfaceVariant: C.dust,
    surfaceContainerLowest: C.floor,
    surfaceContainerLow: C.mat,
    surfaceContainer: C.mat,
    surfaceContainerHigh: C.steel,
    surfaceContainerHighest: C.steel,
    outline: C.rim,
    outlineVariant: C.rim,
  );

  TextStyle t(String f, double s, FontWeight w, {double? h, double ls = 0}) =>
      TextStyle(
        fontFamily: f,
        fontSize: s,
        fontWeight: w,
        height: h,
        letterSpacing: ls,
        color: C.chalk,
      );

  final text = TextTheme(
    displayLarge: t(display, 64, FontWeight.w700, h: 1),
    displayMedium: t(display, 48, FontWeight.w700, h: 1),
    displaySmall: t(display, 36, FontWeight.w700, h: 1.05),
    headlineMedium: t(display, 30, FontWeight.w700, h: 1.1),
    headlineSmall: t(display, 26, FontWeight.w600, h: 1.1),
    titleLarge: t(display, 24, FontWeight.w600, h: 1.15, ls: 0.2),
    titleMedium: t(body, 16, FontWeight.w600, h: 1.3),
    titleSmall: t(body, 14, FontWeight.w600, h: 1.3),
    bodyLarge: t(body, 16, FontWeight.w400, h: 1.45),
    bodyMedium: t(body, 14, FontWeight.w400, h: 1.45),
    bodySmall: t(body, 12.5, FontWeight.w400, h: 1.4).copyWith(color: C.dust),
    labelLarge: t(body, 14, FontWeight.w600, ls: 0.2),
    labelMedium: t(body, 12.5, FontWeight.w500),
    labelSmall: t(body, 11, FontWeight.w500).copyWith(color: C.dust),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.floor,
    fontFamily: body,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: C.floor,
      surfaceTintColor: Colors.transparent,
      foregroundColor: C.chalk,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: t(display, 28, FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: C.mat,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: const DividerThemeData(color: C.rim, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.mat,
      surfaceTintColor: Colors.transparent,
      indicatorColor: C.steel,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: body,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? C.chalk : C.dust,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.red,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(
          fontFamily: body,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.chalk,
        side: const BorderSide(color: C.rim),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.chalk,
        textStyle: const TextStyle(
          fontFamily: body,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: C.red,
      foregroundColor: Colors.white,
      elevation: 2,
      extendedTextStyle: const TextStyle(
        fontFamily: body,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.steel,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: const TextStyle(color: C.dust),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: C.chalk, width: 1.5),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        side: const WidgetStatePropertyAll(BorderSide(color: C.rim)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? C.chalk : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? C.floor : C.chalk,
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: body, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.steel,
      side: BorderSide.none,
      labelStyle: const TextStyle(
        fontFamily: body,
        fontSize: 12.5,
        color: C.chalk,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // Keep an icon snug against its label (the default box leaves a wide gap).
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      avatarBoxConstraints: const BoxConstraints.tightFor(
        width: 18,
        height: 18,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.mat,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: t(display, 26, FontWeight.w700),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.mat,
      surfaceTintColor: Colors.transparent,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: const BorderSide(color: C.dust, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? C.green : Colors.transparent,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: C.red,
      linearTrackColor: C.steel,
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: C.dust,
      collapsedIconColor: C.dust,
    ),
    listTileTheme: const ListTileThemeData(iconColor: C.dust),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.chalk,
      contentTextStyle: TextStyle(fontFamily: body, color: C.floor),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// A section title used between groups of content (quiet, not a card).
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;
  const SectionTitle(
    this.text, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(4, 20, 4, 8),
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// Small coloured "plate" dot used as a key/legend marker.
class PlateDot extends StatelessWidget {
  final Color color;
  final double size;
  const PlateDot(this.color, {super.key, this.size = 10});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Keeps page content clear of a side camera / status column (iPhone Duo front
/// screen) while the page background and app bar still run edge to edge.
class SideSafe extends StatelessWidget {
  final Widget child;
  const SideSafe({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, bottom: false, child: child);
}
