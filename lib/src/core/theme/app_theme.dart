import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF101922);
  static const Color surface = Color(0xFF1B2732);
  static const Color surfaceHigh = Color(0xFF263645);
  static const Color outline = Color(0xFF5F768C); // Controls
  static const Color divider = Color(0xFF334556);

  static const Color text = Color(0xFFEDF2F7);
  static const Color textMuted = Color(0xFFA3B5C7);

  /// Blue always means a decision, and amber always means a memory.
  static const Color decision = Color(0xFF8FBCFF);
  static const Color memory = Color(0xFFF2C46D);
  static const Color danger = Color(0xFFFF9C91);

  /// Text and icons on top of [decision] or [memory].
  static const Color onAccent = Color(0xFF0C1A29);

  static const double radius = 20;

  /// Keeps lines readable on tablets and desktop.
  static const double maxContentWidth = 640;

  static const _displayFont = 'FamiljenGrotesk';
  static const _bodyFont = 'Inter';

  static ThemeData get darkTheme {
    const colors = ColorScheme.dark(
      primary: decision,
      onPrimary: onAccent,
      secondary: memory,
      onSecondary: onAccent,
      surface: background,
      onSurface: text,
      onSurfaceVariant: textMuted,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      secondaryContainer: surfaceHigh,
      onSecondaryContainer: text,
      outline: outline,
      outlineVariant: divider,
      error: danger,
      onError: onAccent,
    );

    TextStyle display(double size, double height) => TextStyle(
          fontFamily: _displayFont,
          fontWeight: FontWeight.w600,
          fontSize: size,
          height: height,
          letterSpacing: -0.01 * size,
          color: text,
        );

    TextStyle body(double size, double height, {Color color = text, FontWeight? weight}) => TextStyle(
          fontFamily: _bodyFont,
          fontWeight: weight ?? FontWeight.w400,
          fontSize: size,
          height: height,
          letterSpacing: 0,
          color: color,
        );

    final textTheme = TextTheme(
      displaySmall: display(36, 1.1), // Screen statements
      headlineMedium: display(30, 1.15), // The main answer on a screen
      titleLarge: display(21, 1.25), // Answers in lists, app bar titles
      titleMedium: body(16, 1.3, weight: FontWeight.w600),
      bodyLarge: body(16, 1.5),
      bodyMedium: body(14, 1.45, color: textMuted),
      labelLarge: body(15, 1.3, weight: FontWeight.w600),
      labelMedium: body(13, 1.3, color: textMuted, weight: FontWeight.w600),
    );

    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: _bodyFont,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      iconTheme: const IconThemeData(color: textMuted),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: surfaceHigh,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelMedium!.copyWith(
            color: states.contains(WidgetState.selected) ? text : textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: states.contains(WidgetState.selected) ? text : textMuted),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: textTheme.bodyLarge!.copyWith(color: textMuted),
        errorStyle: textTheme.bodyMedium!.copyWith(color: danger),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        enabledBorder: border(outline),
        focusedBorder: border(decision, 2),
        errorBorder: border(danger),
        focusedErrorBorder: border(danger, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 56),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 56),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: text,
          side: const BorderSide(color: outline),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: textTheme.labelLarge)),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onAccent : textMuted,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: textMuted,
          selectedForegroundColor: text,
          selectedBackgroundColor: surfaceHigh,
          side: const BorderSide(color: outline),
          textStyle: textTheme.labelMedium,
          minimumSize: const Size(0, 48),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: surfaceHigh,
        checkmarkColor: text,
        labelStyle: textTheme.labelMedium!.copyWith(color: text),
        side: const BorderSide(color: outline),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        contentTextStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(color: divider, space: 1, thickness: 1),
    );
  }
}
