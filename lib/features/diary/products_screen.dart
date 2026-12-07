// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/open_food_facts.dart';
import '../../domain/food/food.dart';
import '../../domain/food/meal.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen(this.db, {super.key});
  final AppDatabase db;
  @override
  State<ProductsScreen> createState() => _ProductsState();
}

class _ProductsState extends State<ProductsScreen> {
  final source = OpenFoodFactsSource();
  var results = <Food>[];
  bool busy = false;
  String message = 'Busca por nombre o escanea el código del empaque.';
  @override
  void dispose() {
    source.close();
    super.dispose();
  }

  void select(Food food) {
    final kcal = food.kcalPer100g;
    Navigator.pop(
        context,
        Meal(food.name,
            [Portion(food.name, 100, 100, kcal, kcal, 'Etiqueta · 100 g')]));
  }

  Future<void> search(String text) async {
    if (busy || text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final cached = await widget.db.foods(text.trim());
      final hits = cached.map(Food.fromMap).toList();
      var offline = false;
      try {
        final online = await source
            .search(text.trim())
            .timeout(const Duration(seconds: 8));
        for (final food in online) {
          await widget.db.cacheFood(food.toMap());
          if (!hits
              .any((f) => f.barcode == food.barcode && f.name == food.name)) {
            hits.add(food);
          }
        }
      } catch (_) {
        offline = true;
      }
      if (mounted) {
        setState(() {
          results = hits;
          message = offline
              ? 'Sin conexión. Se muestran los productos guardados.'
              : hits.isEmpty
                  ? 'No se encontraron productos.'
                  : 'Datos de Open Food Facts por 100 g';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> scan() async {
    var detected = false;
    final code = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (ctx) => Scaffold(
                appBar: AppBar(title: const Text('Escanear producto')),
                body: MobileScanner(onDetect: (capture) {
                  final value = capture.barcodes.firstOrNull?.rawValue;
                  if (!detected && value != null) {
                    detected = true;
                    Navigator.pop(ctx, value);
                  }
                }))));
    if (code == null || !mounted) return;
    setState(() => busy = true);
    try {
      final rows = await widget.db.db
          .query('foods', where: 'barcode = ?', whereArgs: [code], limit: 1);
      final food = rows.isEmpty
          ? await source.byBarcode(code).timeout(const Duration(seconds: 8))
          : Food.fromMap(rows.first);
      if (food != null) {
        if (rows.isEmpty) await widget.db.cacheFood(food.toMap());
        if (mounted) select(food);
      } else if (mounted) {
        setState(() => message = 'Producto sin información nutricional.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => message = 'No se pudo consultar el producto.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Productos empacados')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
            onSubmitted: search,
            textInputAction: TextInputAction.search,
            decoration:
                const InputDecoration(labelText: 'Nombre del producto')),
        TextButton.icon(
            onPressed: busy ? null : scan,
            icon: const Icon(Icons.barcode_reader),
            label: const Text('Escanear código de barras')),
        if (busy) const LinearProgressIndicator(),
        Text(message),
        for (final food in results)
          ListTile(
              title: Text(food.name),
              subtitle: Text('${food.kcalPer100g.round()} kcal por 100 g'),
              onTap: () => select(food)),
      ]));
}
