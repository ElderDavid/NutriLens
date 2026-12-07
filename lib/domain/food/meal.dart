const mealTimes = ['Desayuno', 'Almuerzo', 'Cena', 'Merienda'];

/// An edible portion. Ranges represent preparation and visual uncertainty.
class Portion {
  const Portion(this.name, this.gramsLow, this.gramsHigh, this.kcalLow,
      this.kcalHigh, this.measure);
  final String name;
  final double gramsLow, gramsHigh, kcalLow, kcalHigh;
  final String measure;

  double get grams => (gramsLow + gramsHigh) / 2;
  Portion scaled(double factor) => Portion(name, gramsLow * factor,
      gramsHigh * factor, kcalLow * factor, kcalHigh * factor, measure);
  Portion atGrams(double weight) => Portion(name, weight, weight,
      kcalLow * weight / grams, kcalHigh * weight / grams, measure);

  Map<String, Object> toJson() => {
        'name': name,
        'gramsLow': gramsLow,
        'gramsHigh': gramsHigh,
        'kcalLow': kcalLow,
        'kcalHigh': kcalHigh,
        'measure': measure,
      };
  factory Portion.fromJson(Map<String, dynamic> row) => Portion(
      row['name'] as String,
      (row['gramsLow'] as num).toDouble(),
      (row['gramsHigh'] as num).toDouble(),
      (row['kcalLow'] as num).toDouble(),
      (row['kcalHigh'] as num).toDouble(),
      row['measure'] as String);
}

String range(double low, double high) => low.round() == high.round()
    ? '${low.round()}'
    : '${low.round()}–${high.round()}';

class Meal {
  const Meal(this.title, this.parts);
  final String title;
  final List<Portion> parts;
  double get low => parts.fold(0, (sum, p) => sum + p.kcalLow);
  double get high => parts.fold(0, (sum, p) => sum + p.kcalHigh);
  String get calories => '${range(low, high)} kcal';
}

class DiaryMeal {
  const DiaryMeal(this.id, this.time, this.category, this.meal);
  final int id;
  final DateTime time;
  final String category;
  final Meal meal;
}
