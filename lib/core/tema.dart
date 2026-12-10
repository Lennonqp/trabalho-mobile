import 'package:flutter/material.dart';

class Tema {
  static const verde = Color(0xFF2E7D32);
  static const verdeClaro = Color(0xFFA5D6A7);
  static const azulAgua = Color(0xFF0277BD);
  static const alerta = Color(0xFFE65100);
  static const erro = Color(0xFFC62828);

  static ThemeData get claro {
    final esquema = ColorScheme.fromSeed(seedColor: verde);
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: esquema,
      appBarTheme: AppBarTheme(
        backgroundColor: esquema.primary,
        foregroundColor: esquema.onPrimary,
        centerTitle: false,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}
