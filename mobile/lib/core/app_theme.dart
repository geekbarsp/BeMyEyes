import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData build(
      {required bool dark, required bool highContrast, required double scale}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: highContrast ? Colors.yellow : Colors.indigo,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: dark && highContrast ? Colors.black : null,
      textTheme: dark
          ? Typography.material2021(platform: TargetPlatform.android).white
          : Typography.material2021(platform: TargetPlatform.android).black,
      visualDensity: VisualDensity.standard,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(72),
            textStyle:
                TextStyle(fontSize: 20 * scale, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
