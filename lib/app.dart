// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme.dart';
import 'data/local/app_database.dart';
import 'features/home/home_screen.dart';

class NutriLensApp extends StatelessWidget {
  const NutriLensApp({required this.database, super.key});
  final AppDatabase database;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'NutriLens AI',
        debugShowCheckedModeBanner: false,
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO')],
        // ignore: deprecated_member_use
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: appTheme,
        home: HomeScreen(database: database),
      );
}
