import 'package:flutter/material.dart';

/// Tema base. Si el equipo ya tiene el Design System de la Semana 2,
/// reemplazar [semilla] y estos valores por los del Design System.
class AppTheme {
  AppTheme._();

  static const Color semilla = Color(0xFF3F51B5);

  static ThemeData claro() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: semilla),
        visualDensity: VisualDensity.standard,
      );

  static ThemeData oscuro() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: semilla,
          brightness: Brightness.dark,
        ),
      );
}
