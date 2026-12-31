import 'package:material_ui/material_ui.dart';

ThemeData maifilTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final background = Color(light ? 0xFFF3F5F9 : 0xFF131314);
  final text = Color(light ? 0xFF1F1F1F : 0xFFE6E6E6);
  final primary = Color(light ? 0xFF0B57D0 : 0xFFA8C7FA);

  return ThemeData(
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B57D0),
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: Color(light ? 0xFFFFFFFF : 0xFF062E6F),
          surface: Color(light ? 0xFFFFFFFF : 0xFF1C1D1F),
          onSurface: text,
          onSurfaceVariant: Color(light ? 0xFF5C6066 : 0xFFA9ADB3),
          secondaryContainer: Color(light ? 0xFFD3E3FD : 0xFF24426E),
          onSecondaryContainer: Color(light ? 0xFF0A2A5E : 0xFFDBE7FD),
          outlineVariant: Color(light ? 0xFFE4E7EB : 0xFF303236),
        ),
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    // Always visible, and big enough to grab with a thumb.
    scrollbarTheme: ScrollbarThemeData(
      thumbVisibility: const WidgetStatePropertyAll(true),
      trackVisibility: const WidgetStatePropertyAll(true),
      interactive: true,
      thickness: const WidgetStatePropertyAll(12),
      radius: const Radius.circular(6),
      minThumbLength: 64,
      crossAxisMargin: 2,
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.dragged)
            ? primary
            : Color(light ? 0xFF9AA3AF : 0xFF6B7076),
      ),
      trackColor: const WidgetStatePropertyAll(Colors.transparent),
      trackBorderColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
