// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const ink = Color(0xFF18352D);
const leaf = Color(0xFF2E7258);
const canvas = Color(0xFFF5F7F2);
const lime = Color(0xFFD7EF9B);

final appTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: canvas,
  colorScheme: ColorScheme.fromSeed(seedColor: leaf, surface: canvas),
  appBarTheme: const AppBarTheme(backgroundColor: canvas, foregroundColor: ink),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  ),
);
