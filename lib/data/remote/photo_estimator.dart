import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class EstimatedItem {
  const EstimatedItem({required this.name, required this.gramsLow,
    required this.gramsHigh, required this.kcalLow, required this.kcalHigh});
  final String name;
  final int gramsLow;
  final int gramsHigh;
  final int kcalLow;
  final int kcalHigh;
}

class FoodEstimate {
  const FoodEstimate({required this.items, required this.notice});
  final List<EstimatedItem> items;
  final String notice;
}

abstract interface class PhotoEstimator {
  Future<FoodEstimate> estimate(File image);
}

/// Production adapter: provider credentials stay on the server.
class BackendPhotoEstimator implements PhotoEstimator {
  BackendPhotoEstimator({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? const String.fromEnvironment('NUTRILENS_API_BASE_URL');
  final http.Client _client;
  final String _baseUrl;

  @override
  Future<FoodEstimate> estimate(File image) async {
    if (_baseUrl.isEmpty) throw StateError('El análisis por foto no está configurado.');
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/v1/food-estimates'))
      ..files.add(await http.MultipartFile.fromPath('image', image.path));
    final response = await http.Response.fromStream(await _client.send(request));
    if (response.statusCode != 200) throw HttpException('No se pudo estimar la comida.');
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['estimate_kind'] != 'estimate' || json['provider'] == 'mock') {
      throw const FormatException('El servidor no devolvió una estimación verificable.');
    }
    final items = (json['items'] as List<dynamic>).map((value) {
      final item = value as Map<String, dynamic>;
      return EstimatedItem(name: item['name'] as String,
        gramsLow: item['grams_low'] as int, gramsHigh: item['grams_high'] as int,
        kcalLow: item['kcal_low'] as int, kcalHigh: item['kcal_high'] as int);
    }).toList();
    return FoodEstimate(items: items,
      notice: 'Estimación visual: revisa ingredientes y porciones antes de guardar.');
  }
}

/// Synthetic fixture for tests only. Never represents image recognition.
class MockPhotoEstimator implements PhotoEstimator {
  @override
  Future<FoodEstimate> estimate(File image) async => const FoodEstimate(
    items: [], notice: 'MOCK DE PRUEBA: sin reconocimiento de imagen.');
}
