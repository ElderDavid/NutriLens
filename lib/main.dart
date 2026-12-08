// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'data/local/caribbean_catalog.dart';
import 'data/local/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_CO');
  await loadCatalog();
  final database = AppDatabase();
  await database.open();
  runApp(NutriLensApp(database: database));
}
