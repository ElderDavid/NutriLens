class Food {
  const Food({required this.name, required this.kcalPer100g,
    required this.proteinPer100g, required this.carbsPer100g,
    required this.fatPer100g, this.barcode, this.brand,
    this.source = 'Open Food Facts'});

  final String name;
  final double kcalPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final String? barcode;
  final String? brand;
  final String source;

  int caloriesFor(double grams) => (kcalPer100g * grams / 100).round();

  Map<String, Object?> toMap() => {
    'barcode': barcode, 'name': name, 'brand': brand,
    'kcal_100g': kcalPer100g, 'protein_100g': proteinPer100g,
    'carbs_100g': carbsPer100g, 'fat_100g': fatPer100g, 'source': source,
  };

  factory Food.fromMap(Map<String, Object?> map) => Food(
    barcode: map['barcode'] as String?, name: map['name'] as String,
    brand: map['brand'] as String?,
    kcalPer100g: (map['kcal_100g'] as num).toDouble(),
    proteinPer100g: (map['protein_100g'] as num).toDouble(),
    carbsPer100g: (map['carbs_100g'] as num).toDouble(),
    fatPer100g: (map['fat_100g'] as num).toDouble(),
    source: map['source'] as String? ?? 'Open Food Facts',
  );
}
