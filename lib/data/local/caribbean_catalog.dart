import '../../domain/food/meal.dart';

Portion _portion(String name, String measure, double grams, double lowPer100,
        double highPer100) =>
    Portion(name, grams, grams, lowPer100 * grams / 100,
        highPer100 * grams / 100, '$measure ≈ ${grams.round()} g');

final ingredients = <String, Portion>{
  'arroz': _portion('Arroz blanco cocido', '½ taza', 85, 120, 155),
  'fideo': _portion('Arroz de fideos', '½ taza', 85, 135, 185),
  'coco': _portion('Arroz con coco', '½ taza', 85, 155, 235),
  'carne': _portion('Carne asada', '1 presa sin hueso', 100, 175, 260),
  'desmechada': _portion('Carne desmechada en hogao', '½ taza', 100, 145, 230),
  'molida': _portion('Carne molida guisada', '½ taza', 100, 165, 260),
  'guiso': _portion('Carne guisada con su salsa', '1 cucharón', 120, 135, 225),
  'pollo': _portion('Pechuga a la plancha', '1 filete', 110, 150, 195),
  'pollog': _portion('Pollo guisado', '1 presa sin hueso', 100, 140, 220),
  'pescado': _portion('Pescado frito', '1 filete sin espinas', 120, 170, 270),
  'pescadog': _portion('Pescado guisado', '1 filete con salsa', 120, 110, 180),
  'tajada': _portion('Tajadas de plátano maduro', '3 tajadas', 65, 210, 320),
  'patacon': _portion('Patacón', '1 unidad', 45, 220, 330),
  'maduro': _portion('Plátano maduro asado', '½ unidad', 100, 115, 155),
  'guineo': _portion(
      'Guineo verde cocido (cayeye sin adiciones)', '1 guineo', 85, 85, 125),
  'yuca': _portion('Yuca cocida', '1 trozo', 90, 105, 160),
  'papa': _portion('Papa cocida', '1 unidad pequeña', 80, 70, 95),
  'papas': _portion('Papas a la francesa', '1 puñado', 80, 240, 340),
  'queso': _portion('Queso costeño', '1 tajada', 30, 255, 345),
  'mantequilla': _portion('Mantequilla', '1 cucharadita', 5, 700, 750),
  'aceite': _portion('Aceite adicional', '1 cucharadita', 5, 880, 900),
  'suero': _portion('Suero costeño', '1 cucharada', 15, 120, 235),
  'arepa': _portion('Arepa de maíz asada', '1 mediana', 65, 170, 235),
  'arepah': _portion('Arepa de huevo frita', '1 unidad', 110, 225, 340),
  'bollo': _portion('Bollo limpio de maíz', '½ bollo', 75, 120, 190),
  'bolloy': _portion('Bollo de yuca', '½ bollo', 75, 130, 195),
  'huevo': _portion('Huevo cocido', '1 unidad', 50, 135, 165),
  'revuelto': _portion(
      'Huevo perico con tomate y cebolla', '1 huevo preparado', 65, 130, 200),
  'frito': _portion('Huevo frito', '1 unidad', 55, 180, 255),
  'lenteja': _portion('Lentejas guisadas', '½ taza', 100, 90, 150),
  'frijol': _portion('Fríjoles guisados', '½ taza', 100, 85, 155),
  'ensalada':
      _portion('Ensalada de tomate, cebolla y repollo', '½ taza', 65, 20, 45),
  'sanduche': _portion('Sánduche de jamón y queso', '1 unidad', 120, 205, 310),
  'salchipapa': _portion('Salchipapa con salchicha y salsas',
      '1 porción individual', 300, 200, 340),
  'pizza': _portion('Pizza de queso o jamón', '1 tajada', 100, 220, 325),
  'perro': _portion('Perro caliente con salsas', '1 unidad', 180, 210, 335),
  'hamburguesa':
      _portion('Hamburguesa con carne, pan y salsa', '1 unidad', 220, 205, 310),
  'empanada': _portion('Empanada de carne frita', '1 unidad', 75, 215, 325),
  'caldo': _portion('Caldo de costilla con papa', '1 taza', 240, 40, 95),
  'sopa': _portion('Sopa de verduras con pollo', '1 taza', 240, 35, 80),
  'banano': _portion('Banano maduro', '1 pequeño sin cáscara', 85, 80, 100),
  'papaya': _portion('Papaya picada', '1 taza', 140, 35, 50),
  'jugo': _portion('Jugo de fruta en agua con azúcar', '1 vaso', 240, 30, 65),
  'cafe': _portion('Café con leche sin azúcar', '1 pocillo', 120, 20, 55),
  'azucar': _portion('Azúcar', '1 cucharadita', 4, 385, 405),
  'agua': _portion('Agua', '1 vaso', 240, 0, 0),
};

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
