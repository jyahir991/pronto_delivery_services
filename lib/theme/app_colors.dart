import 'package:flutter/material.dart';

class AppColors {
  AppColors._(); // constructor privado para evitar instancias

  // Equivalente a Colors.white70 -> opacidad ~0.7 -> 0xB3FFFFFF
  static const Color background = Color(0xB3FFFFFF);

  // Color.fromARGB(220, 255, 213, 0) -> 0xDCFFD500
  static const Color accent = Color(0xDCFFD500);

  // Gris oscuro original
  static const Color darkGrey = Color(0xFF212121);
}