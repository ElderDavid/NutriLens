import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../../domain/food/meal.dart';
import '../local/caribbean_catalog.dart';

abstract interface class PhotoEstimator {
  Future<List<Portion>> estimate(File image);
}

class BackendPhotoEstimator implements PhotoEstimator {
  const BackendPhotoEstimator();
  static const endpoint = String.fromEnvironment('NUTRILENS_API_BASE_URL',
      defaultValue: 'https://nutrilens-vision.elder0299.workers.dev');

  @override
  Future<List<Portion>> estimate(File image) async {
    final uri = Uri.parse(endpoint).resolve('/v1/food-estimates');
    if (uri.scheme != 'https') throw StateError('El servidor requiere HTTPS.');
    // Export only pixels. This removes camera EXIF (including GPS) before upload.
    final codec = await ui.instantiateImageCodec(await image.readAsBytes());
    final frame = await codec.getNextFrame();
    codec.dispose();
    final pixels = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    if (pixels == null || pixels.lengthInBytes > 3 * 1024 * 1024) {
      throw StateError('Prueba con una foto más pequeña.');
    }
    final request = http.MultipartRequest('POST', uri)
      ..followRedirects = false
      ..files.add(http.MultipartFile.fromBytes('image',
          pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
          filename: 'plato.png', contentType: MediaType('image', 'png')));
    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        throw StateError(switch (response.statusCode) {
          503 => 'El servidor de fotos necesita una clave de Groq activa.',
          429 => 'Se alcanzó el límite de fotos. Intenta más tarde.',
          413 => 'La imagen es demasiado grande.',
          _ => 'No se pudo analizar la foto. Puedes registrar el plato a mano.',
        });
      }
      return parsePhotoEstimate(jsonDecode(utf8.decode(response.bodyBytes)));
    } finally {
      client.close();
    }
  }
}

List<Portion> parsePhotoEstimate(dynamic data) {
  if (data is! Map ||
      data['estimate_kind'] != 'estimate' ||
      data['provider'] is! String ||
      data['provider'] == 'mock' ||
      data['items'] is! List ||
      (data['items'] as List).length > 16) {
    throw const FormatException('Estimación inválida');
  }
  return (data['items'] as List).map((row) {
    if (row is! Map ||
        row['name'] is! String ||
        (row['name'] as String).trim().isEmpty) {
      throw const FormatException('Alimento inválido');
    }
    int read(String key, int min, int max) {
      final value = row[key];
      if (value is! int || value < min || value > max) {
        throw const FormatException('Rango inválido');
      }
      return value;
    }

    final g = read('grams_low', 1, 3000);
    final high = read('grams_high', g, 3000);
    final id = row['catalog_id'];
    if (id is String && ingredients.containsKey(id)) {
      return catalogPortion(id, g.toDouble(), high.toDouble(), fromPhoto: true);
    }
    final k = read('kcal_low', 0, 30000);
    return Portion(row['name'], g.toDouble(), high.toDouble(), k.toDouble(),
        read('kcal_high', k, 30000).toDouble(), 'Estimación visual',
        fromPhoto: true);
  }).toList();
}
