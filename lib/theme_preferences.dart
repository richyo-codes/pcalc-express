import 'package:flutter/material.dart';
import 'package:pcalc_express/eink_device.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppTheme {
  system,
  light,
  dark,
  eink;

  ThemeMode get materialMode => switch (this) {
    AppTheme.system => ThemeMode.system,
    AppTheme.dark => ThemeMode.dark,
    _ => ThemeMode.light,
  };
}

final themeModeNotifier = ValueNotifier<AppTheme>(AppTheme.system);

final MaterialColor appThemeColor = MaterialColor(
  Colors.red.shade900.toARGB32(),
  <int, Color>{
    50: Colors.red.shade50,
    100: Colors.red.shade100,
    200: Colors.red.shade200,
    300: Colors.red.shade300,
    400: Colors.red.shade400,
    500: Colors.red.shade500,
    600: Colors.red.shade600,
    700: Colors.red.shade700,
    800: Colors.red.shade800,
    900: Colors.red.shade900,
  },
);

bool isEinkTheme(BuildContext context) =>
    Theme.of(context).extension<EinkTheme>() != null;

bool usesEinkBehavior(BuildContext context) =>
    einkDeviceNotifier.value || isEinkTheme(context);

class EinkTheme extends ThemeExtension<EinkTheme> {
  const EinkTheme();
  @override
  EinkTheme copyWith() => this;
  @override
  EinkTheme lerp(covariant EinkTheme? other, double t) => this;
}

const _tooltipTheme = TooltipThemeData(
  waitDuration: Duration(milliseconds: 850),
);

ThemeData buildAppLightTheme() => _calculatorTheme(Brightness.light);

ThemeData buildAppDarkTheme() => _calculatorTheme(Brightness.dark);

ThemeData _calculatorTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFFAC2430),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFFFFA49C) : appThemeColor,
        onPrimary: dark ? const Color(0xFF471015) : Colors.white,
        surface: dark ? const Color(0xFF121519) : const Color(0xFFF5F6F8),
        onSurface: dark ? const Color(0xFFF2F4F7) : const Color(0xFF191E27),
        onSurfaceVariant: dark
            ? const Color(0xFFB5BDC9)
            : const Color(0xFF505B6A),
        surfaceContainerLowest: dark ? const Color(0xFF1B2027) : Colors.white,
        surfaceContainerLow: dark
            ? const Color(0xFF20252D)
            : const Color(0xFFEEF1F5),
        surfaceContainer: dark
            ? const Color(0xFF242A33)
            : const Color(0xFFE7EBF1),
        surfaceContainerHigh: dark
            ? const Color(0xFF2A303A)
            : const Color(0xFFE1E6ED),
        surfaceContainerHighest: dark
            ? const Color(0xFF323A46)
            : const Color(0xFFD9E0E9),
        outlineVariant: dark
            ? const Color(0xFF414955)
            : const Color(0xFFCCD3DC),
      );
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  return ThemeData(
    tooltipTheme: _tooltipTheme,
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      titleTextStyle: TextStyle(
        color: colors.onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, thickness: 1),
    listTileTheme: ListTileThemeData(iconColor: colors.onSurfaceVariant),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: colors.surface),
  );
}

ThemeData buildEinkTheme() {
  const colors = ColorScheme.light(
    primary: Colors.black,
    onPrimary: Colors.white,
    primaryContainer: Colors.white,
    onPrimaryContainer: Colors.black,
    secondary: Colors.black,
    onSecondary: Colors.white,
    secondaryContainer: Colors.white,
    onSecondaryContainer: Colors.black,
    tertiary: Colors.black,
    onTertiary: Colors.white,
    tertiaryContainer: Colors.white,
    onTertiaryContainer: Colors.black,
    surface: Colors.white,
    onSurface: Colors.black,
    onSurfaceVariant: Colors.black,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: Colors.white,
    outline: Colors.black,
    outlineVariant: Colors.black,
    error: Colors.black,
    onError: Colors.white,
    errorContainer: Colors.white,
    onErrorContainer: Colors.black,
    surfaceTint: Colors.transparent,
  );
  return ThemeData(
    tooltipTheme: _tooltipTheme,
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: Colors.white,
    extensions: const [EinkTheme()],
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    dividerColor: Colors.black,
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: Colors.black,
      checkmarkColor: Colors.white,
      secondaryLabelStyle: TextStyle(color: Colors.white),
      side: BorderSide(color: Colors.black),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        side: const BorderSide(color: Colors.black),
        minimumSize: const Size(48, 48),
        animationDuration: Duration.zero,
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(side: BorderSide(color: Colors.black)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(side: BorderSide(color: Colors.black)),
    ),
  );
}

Future<void> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  final savedMode = prefs.getString('themeMode');
  final modeString =
      savedMode ?? (einkDeviceNotifier.value ? 'eink' : 'system');
  switch (modeString) {
    case 'light':
      themeModeNotifier.value = AppTheme.light;
      break;
    case 'dark':
      themeModeNotifier.value = AppTheme.dark;
      break;
    case 'eink':
      themeModeNotifier.value = AppTheme.eink;
      break;
    default:
      themeModeNotifier.value = AppTheme.system;
  }
}

Future<void> saveThemeMode(AppTheme mode) async {
  final prefs = await SharedPreferences.getInstance();
  final modeString = mode.name;
  await prefs.setString('themeMode', modeString);
}
