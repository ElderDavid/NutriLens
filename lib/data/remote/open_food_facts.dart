import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../domain/food/food.dart';

class OpenFoodFactsSource {
  OpenFoodFactsSource({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  void close() => _client.close();

  Future<Food?> byBarcode(String barcode) async {
    final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$barcode',
      {'fields': 'code,product_name,brands,nutriments'});
    final response = await _client.get(uri,
      headers: {'User-Agent': 'NutriLensAI/0.1 (offline-first nutrition app)'});
    if (response.statusCode != 200) return null;
    return _parse(jsonDecode(response.body) as Map<String, dynamic>, barcode);
  }

  Future<List<Food>> search(String query) async {
    final uri = Uri.https('world.openfoodfacts.org', '/api/v2/search', {
      'search_terms': query, 'fields': 'code,product_name,brands,nutriments', 'page_size': '20',
    });
    final response = await _client.get(uri,
      headers: {'User-Agent': 'NutriLensAI/0.1 (offline-first nutrition app)'});
    if (response.statusCode != 200) return [];
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return (json['products'] as List<dynamic>? ?? [])
      .whereType<Map<String, dynamic>>()
      .map((item) => _parse(item, item['code'] as String?))
      .whereType<Food>().toList();
  }

  Food? _parse(Map<String, dynamic> root, String? code) {
    final product = root['product'] as Map<String, dynamic>? ?? root;
    final nutrients = product['nutriments'] as Map<String, dynamic>?;
    final name = product['product_name'] as String?;
    final kcalValue = nutrients?['energy-kcal_100g'] as num?;
    final energyKj = nutrients?['energy_100g'] as num?;
    final kcal = kcalValue?.toDouble() ?? (energyKj == null ? null : energyKj / 4.184);
    if (name == null || name.trim().isEmpty || kcal == null) return null;
    return Food(name: name.trim(), brand: product['brands'] as String?,
      barcode: product['code'] as String? ?? code, kcalPer100g: kcal,
      proteinPer100g: (nutrients?['proteins_100g'] as num?)?.toDouble() ?? 0,
      carbsPer100g: (nutrients?['carbohydrates_100g'] as num?)?.toDouble() ?? 0,
      fatPer100g: (nutrients?['fat_100g'] as num?)?.toDouble() ?? 0);
  }
}
