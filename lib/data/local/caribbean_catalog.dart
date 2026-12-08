import 'dart:convert';
import 'package:flutter/services.dart';
import '../../domain/food/meal.dart';

final ingredients = <String, Portion>{};
Future<void> loadCatalog() async {
  if (ingredients.isNotEmpty) return;
  final json =
      jsonDecode(await rootBundle.loadString('backend/ingredients.json'))
          as Map<String, dynamic>;
  for (final entry in json.entries) {
    final row = entry.value as Map<String, dynamic>;
    final g = (row['grams'] as num).toDouble();
    final source =
        row['tcac'] == null ? 'Catálogo local' : 'TCAC · ${row['tcac']}';
    ingredients[entry.key] = Portion(row['name'], g, g, row['low'] * g / 100,
        row['high'] * g / 100, '${row['measure']} ≈ ${g.round()} g · $source',
        catalogId: entry.key, unitGrams: g);
  }
}

Portion catalogPortion(String id, double gramsLow, double gramsHigh,
    {bool fromPhoto = false}) {
  final ref = ingredients[id]!;
  return Portion(
      ref.name,
      gramsLow,
      gramsHigh,
      ref.kcalLow * gramsLow / ref.grams,
      ref.kcalHigh * gramsHigh / ref.grams,
      ref.measure,
      catalogId: id,
      unitGrams: ref.grams,
      fromPhoto: fromPhoto);
}

const preparationGroups = [
  ['maduro', 'tajada', 'patacon', 'guineo'],
  ['pescado', 'pescadog'],
  ['pollo', 'pollog'],
  ['huevo', 'frito', 'revuelto'],
  ['arroz', 'fideo', 'coco'],
  ['carne', 'guiso', 'desmechada', 'molida'],
  ['papa', 'papas']
];
Meal _meal(String title, List<String> ids) =>
    Meal(title, [for (final id in ids) ingredients[id]!]);

final everydayMeals = <String, List<Meal>>{
  'Desayuno': [
    _meal(
        'Arepa asada con queso y huevo perico', ['arepa', 'queso', 'revuelto']),
    _meal('Bollo limpio con queso costeño', ['bollo', 'queso']),
    _meal('Guineo cocido con queso y mantequilla',
        ['guineo', 'queso', 'mantequilla']),
    _meal('Sánduche de jamón y queso', ['sanduche']),
    _meal('Caldo de costilla con arepa', ['caldo', 'arepa']),
    _meal('Arepa de huevo', ['arepah']),
  ],
  'Almuerzo': [
    _meal(
        'Arroz de fideos con queso y platanito', ['fideo', 'queso', 'tajada']),
    _meal('Arroz blanco con carne asada y patacón',
        ['arroz', 'carne', 'patacon', 'ensalada']),
    _meal('Arroz con carne guisada y tajadas', ['arroz', 'guiso', 'tajada']),
    _meal(
        'Pescado frito con arroz y patacones', ['pescado', 'arroz', 'patacon']),
    _meal('Pechuga a la plancha con arroz y ensalada',
        ['pollo', 'arroz', 'ensalada']),
    _meal('Arroz con lentejas y huevo', ['arroz', 'lenteja', 'frito']),
    _meal('Pollo guisado con arroz y yuca', ['pollog', 'arroz', 'yuca']),
    _meal(
        'Pescado guisado con arroz y guineo', ['pescadog', 'arroz', 'guineo']),
    _meal('Carne desmechada con arroz blanco y tajadas',
        ['desmechada', 'arroz', 'tajada', 'ensalada']),
    _meal('Carne molida con arroz, granos y sopa',
        ['molida', 'arroz', 'frijol', 'sopa']),
    _meal('Fríjoles con arroz y maduro', ['frijol', 'arroz', 'maduro']),
  ],
  'Cena': [
    _meal('Maduro asado con queso y mantequilla',
        ['maduro', 'queso', 'mantequilla']),
    _meal('Salchipapa', ['salchipapa']),
    _meal('Pizza por tajadas', ['pizza']),
    _meal('Perro caliente', ['perro']),
    _meal('Hamburguesa con papas', ['hamburguesa', 'papas']),
    _meal('Yuca cocida con queso y suero', ['yuca', 'queso', 'suero']),
    _meal('Arepa con huevo', ['arepa', 'revuelto']),
  ],
  'Merienda': [
    _meal('Empanada y jugo', ['empanada', 'jugo']),
    _meal('Papaya picada', ['papaya']),
    _meal('Café con leche y bollo de yuca', ['cafe', 'bolloy']),
    _meal('Banano', ['banano']),
  ],
};

const budgetMeals = {
  'Arroz con lentejas y huevo',
  'Guineo cocido con queso y mantequilla',
  'Fríjoles con arroz y maduro',
  'Arepa con huevo',
  'Bollo limpio con queso costeño',
  'Arroz de fideos con queso y platanito',
};

String searchKey(String input) {
  var value = input.toLowerCase().trim();
  for (final pair in ['áa', 'ée', 'íi', 'óo', 'úu', 'üu']) {
    value = value.replaceAll(pair[0], pair[1]);
  }
  return value;
}
