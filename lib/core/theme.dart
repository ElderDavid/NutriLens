// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const ink = Color(0xFF1C302A);
const leaf = Color(0xFF184D41);
const canvas = Color(0xFFFFFDF7);
const apricot = Color(0xFFFFB16C);
const border = Color(0xFFDEDED2);
const displayTitle = TextStyle(
    fontFamily: 'serif',
    fontSize: 38,
    height: 1.12,
    color: ink,
    letterSpacing: -1.4);
const sectionTitle = TextStyle(fontFamily: 'serif', fontSize: 25, color: ink);

final appTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: canvas,
  colorScheme: ColorScheme.fromSeed(seedColor: leaf, surface: canvas).copyWith(
      primary: leaf,
      onPrimary: Colors.white,
      onSurface: ink,
      secondaryContainer: const Color(0xFFE9EFDF)),
  appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
          color: ink,
          fontSize: 23,
          fontFamily: 'serif',
          fontWeight: FontWeight.bold)),
  filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
  outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
  cardTheme: CardThemeData(
      color: canvas,
      elevation: 0,
      shape: RoundedRectangleBorder(
          side: const BorderSide(color: border),
          borderRadius: BorderRadius.circular(16))),
  inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: canvas,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
);
