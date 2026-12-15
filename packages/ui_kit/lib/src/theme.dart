import 'package:material_ui/material_ui.dart';

/// Colours and shapes from the Kerbside design system: crimson for urgency and SOS,
/// teal for routes, progress and availability.
ThemeData kerbsideTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  Color pick(int l, int d) => Color(light ? l : d);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: pick(0xFF006A63, 0xFF80D5CB),
    onPrimary: pick(0xFFFFFFFF, 0xFF003733),
    primaryContainer: pick(0xFF99EFE5, 0xFF007068),
    onPrimaryContainer: pick(0xFF003733, 0xFF9AF0E5),
    secondary: pick(0xFF006A63, 0xFF80D5CB),
    onSecondary: pick(0xFFFFFFFF, 0xFF003733),
    secondaryContainer: pick(0xFF99EFE5, 0xFF007068),
    onSecondaryContainer: pick(0xFF003733, 0xFF9AF0E5),
    tertiary: pick(0xFF00497F, 0xFFA0CAFF),
    onTertiary: pick(0xFFFFFFFF, 0xFF003259),
    // Rescue crimson: SOS and urgent things only.
    error: const Color(0xFFB91C1C),
    onError: const Color(0xFFFFFFFF),
    errorContainer: pick(0xFFFFDAD6, 0xFF93000A),
    onErrorContainer: pick(0xFF93000A, 0xFFFFDAD6),
    surface: pick(0xFFF9F9FF, 0xFF0C141F),
    onSurface: pick(0xFF151C27, 0xFFDCE2F3),
    onSurfaceVariant: pick(0xFF404754, 0xFFA4ABBB),
    surfaceContainerLowest: pick(0xFFFFFFFF, 0xFF070E19),
    surfaceContainerLow: pick(0xFFF0F3FF, 0xFF151C27),
    surfaceContainer: pick(0xFFE7EEFE, 0xFF19202B),
    surfaceContainerHigh: pick(0xFFE2E8F8, 0xFF232A36),
    surfaceContainerHighest: pick(0xFFDCE2F3, 0xFF2E3541),
    outline: pick(0xFF707785, 0xFF8A91A0),
    outlineVariant: pick(0xFFC0C7D6, 0xFF404754),
  );
  const button = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  const minSize = Size.fromHeight(48);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surfaceContainerLowest,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: button, minimumSize: minSize),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: button, minimumSize: minSize),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
    ),
  );
}
