import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/theme.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/open_food_facts.dart';
import '../../data/remote/photo_estimator.dart';
import '../../domain/food/food.dart';
import '../profile/profile_screen.dart';
import '../weight/weight_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.database, super.key});
  final AppDatabase database;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  final _remote = OpenFoodFactsSource();
  List<Food> _results = [];
  List<Map<String, Object?>> _entries = [];
  Map<String, Object?>? _profile;
  bool _loading = false;
  int _tab = 0;

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    final results = await Future.wait([widget.database.todayEntries(), widget.database.readProfile()]);
    if (!mounted) return;
    setState(() { _entries = results[0] as List<Map<String, Object?>>; _profile = results[1] as Map<String, Object?>?; });
  }

  Future<void> _searchFoods(String value) async {
    if (value.trim().length < 2) return;
    setState(() => _loading = true);
    try {
      final local = await widget.database.foods(value.trim());
      final remote = await _remote.search(value.trim());
      for (final food in remote) { await widget.database.cacheFood(food.toMap()); }
      if (!mounted) return;
      setState(() => _results = [...local.map(Food.fromMap), ...remote.where((item) => !local.any((cached) => cached['barcode'] == item.barcode))]);
    } catch (_) {
      if (!mounted) return;
      final local = await widget.database.foods(value.trim());
      if (!mounted) return;
      setState(() => _results = local.map(Food.fromMap).toList());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sin conexión: mostrando alimentos guardados.')));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _scanBarcode() async {
    final barcode = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const _BarcodeScreen()));
    if (barcode == null || !mounted) return;
    try {
      final food = await _remote.byBarcode(barcode);
      if (food == null) throw StateError('No encontrado');
      await widget.database.cacheFood(food.toMap());
      if (mounted) await _addFood(food);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No encontramos información nutricional para este código.')));
    }
  }

  Future<void> _scanPhoto() async {
    final consent = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Enviar una foto para analizarla'),
      content: const Text('La imagen se enviará al backend configurado para estimar ingredientes y porciones. No continúes si prefieres mantenerla solo en tu dispositivo.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continuar')),
      ],
    ));
    if (consent != true || !mounted) return;
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 82);
    if (photo == null || !mounted) return;
    try {
      final estimate = await BackendPhotoEstimator().estimate(File(photo.path));
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('Revisa la estimación'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(estimate.notice), ...estimate.items.map((item) => ListTile(
            title: Text(item.name),
            subtitle: Text('${item.gramsLow}–${item.gramsHigh} g · ${item.kcalLow}–${item.kcalHigh} kcal'),
            trailing: IconButton(tooltip: 'Elegir porción y agregar', icon: const Icon(Icons.add_circle_outline), onPressed: () async {
              final food = Food(name: item.name,
                kcalPer100g: ((item.kcalLow + item.kcalHigh) / 2) * 100 / ((item.gramsLow + item.gramsHigh) / 2),
                proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 0, source: 'Rango estimado por IA');
              final grams = await _portionDialog(food);
              if (grams == null) return;
              await widget.database.addEntry(label: '${item.name} · estimación', grams: grams, calories: food.caloriesFor(grams).toDouble());
              if (context.mounted) Navigator.pop(context);
              await _refresh();
            }),
          )),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error is StateError ? error.message : 'No se pudo analizar la foto.')));
    }
  }

  Future<void> _addFood(Food food) async {
    final grams = await _portionDialog(food);
    if (grams == null) return;
    await widget.database.addEntry(label: food.name, grams: grams, calories: food.caloriesFor(grams).toDouble());
    await _refresh();
  }

  Future<double?> _portionDialog(Food food) {
    final controller = TextEditingController(text: '100');
    return showDialog<double>(context: context, builder: (context) => AlertDialog(
      title: Text(food.name),
      content: TextField(controller: controller, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Porción en gramos')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () { final grams = double.tryParse(controller.text.replaceAll(',', '.')); Navigator.pop(context, grams != null && grams > 0 ? grams : null); }, child: const Text('Agregar')),
      ],
    ));
  }

  int get _todayKcal => _entries.fold<int>(0, (sum, item) => sum + (item['kcal'] as num).round());
  int? get _goal => _profile?['goal_kcal'] as int?;
  String? get _goalRange {
    final low = _profile?['goal_low'] as int?;
    final high = _profile?['goal_high'] as int?;
    return low == null || high == null ? null : '$low–$high';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Row(children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.eco_rounded, color: ink, size: 21)),
      const SizedBox(width: 10), const Text('NutriLens', style: TextStyle(fontWeight: FontWeight.w800)),
    ]), actions: [IconButton(tooltip: 'Perfil y objetivo', onPressed: () async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileScreen(database: widget.database)));
      await _refresh();
    }, icon: const Icon(Icons.person_outline_rounded))]),
    body: _tab == 1 ? _searchBody() : _tab == 2 ? WeightScreen(database: widget.database) : _homeBody(),
    floatingActionButton: _tab == 0 ? FloatingActionButton.extended(onPressed: _scanPhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Foto')) : null,
    bottomNavigationBar: NavigationBar(selectedIndex: _tab, onDestinationSelected: (index) => setState(() => _tab = index), destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Hoy'),
      NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Alimentos'),
      NavigationDestination(icon: Icon(Icons.monitor_weight_outlined), label: 'Peso'),
    ]),
  );

  Widget _homeBody() => RefreshIndicator(onRefresh: _refresh, child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
    Text(DateFormat('EEEE, d MMMM', 'es_CO').format(DateTime.now()), style: TextStyle(color: Colors.grey.shade700)),
    Text('Tu día, a tu ritmo.', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 18), _calorieCard(), const SizedBox(height: 20),
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text('Registro de hoy', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: ink, fontWeight: FontWeight.w700)),
      Text('${_entries.length} alimentos', style: TextStyle(color: Colors.grey.shade600)),
    ]),
    const SizedBox(height: 8),
    if (_entries.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Tu diario está vacío. Busca un alimento o toma una foto para empezar.'))),
    ..._entries.map((entry) => Card(child: ListTile(
      leading: const CircleAvatar(backgroundColor: Color(0xFFEAF1E8), child: Icon(Icons.restaurant_outlined, color: leaf)),
      title: Text(entry['label'] as String), subtitle: Text('${(entry['grams'] as num).round()} g'),
      trailing: Text('${(entry['kcal'] as num).round()} kcal', style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
    ))),
    const SizedBox(height: 14), _budgetMealsCard(),
  ]));

  Widget _calorieCard() => Card(color: ink, child: Padding(padding: const EdgeInsets.all(22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('CONSUMO REGISTRADO', style: TextStyle(color: Colors.white70, letterSpacing: 1, fontWeight: FontWeight.w700, fontSize: 11)),
    const SizedBox(height: 9), Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text('$_todayKcal', style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800, height: 1)),
      const Padding(padding: EdgeInsets.only(bottom: 4, left: 6), child: Text('kcal', style: TextStyle(color: Colors.white70))),
    const Spacer(), if (_goal != null) Text('$_goalRange kcal · guía', style: const TextStyle(color: Colors.white70)),
    ]),
    const SizedBox(height: 17),
    if (_goal == null)
      const Text('Configura tu perfil para obtener un rango orientativo.', style: TextStyle(color: Colors.white70))
    else ...[
      ClipRRect(borderRadius: BorderRadius.circular(12), child: LinearProgressIndicator(value: (_todayKcal / _goal!).clamp(0, 1), minHeight: 9, backgroundColor: Colors.white24, color: lime)),
      const SizedBox(height: 12),
      const Text('Guía orientativa · ajusta porciones según tu experiencia', style: TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  ])));

  Widget _budgetMealsCard() => Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Row(children: [Icon(Icons.savings_outlined, color: leaf), SizedBox(width: 8), Text('Comer rico, cuidar el bolsillo', style: TextStyle(color: ink, fontWeight: FontWeight.w700))]),
    const SizedBox(height: 10), const Text('Combina alimentos cotidianos: huevo, lentejas, arroz, fríjoles y papa.'),
    const SizedBox(height: 8), TextButton(onPressed: () => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (context) => const SafeArea(child: Padding(padding: EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Ideas para combinar', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)), SizedBox(height: 12),
      Text('• Arroz, lentejas y huevo.\n• Papa, fríjoles y hogao.\n• Arepa, huevo y fruta de temporada.'), SizedBox(height: 10),
      Text('Ajusta cantidades a tu apetito y presupuesto. Estas ideas no son un plan clínico.'),
    ])))), child: const Text('Ver ideas económicas')),
  ])));

  Widget _searchBody() => ListView(padding: const EdgeInsets.all(20), children: [
    Text('Busca lo que comiste', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 14), TextField(controller: _search, onSubmitted: _searchFoods,
      decoration: InputDecoration(hintText: 'Ej. arepa, yogur, lentejas', prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(icon: const Icon(Icons.barcode_reader), tooltip: 'Escanear código de barras', onPressed: _scanBarcode))),
    const SizedBox(height: 8), if (_loading) const LinearProgressIndicator(),
    if (_results.isEmpty && !_loading) const Padding(padding: EdgeInsets.all(18), child: Text('Busca en el catálogo en línea. Los alimentos consultados quedarán disponibles sin conexión.')),
    ..._results.map((food) => Card(child: ListTile(
      title: Text(food.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text('${food.kcalPer100g.round()} kcal / 100 g · ${food.source}${food.brand == null ? '' : ' · ${food.brand}'}'),
      trailing: IconButton(icon: const Icon(Icons.add_circle_outline, color: leaf), onPressed: () => _addFood(food)),
    ))),
  ]);

  @override
  void dispose() { _search.dispose(); super.dispose(); }
}

class _BarcodeScreen extends StatelessWidget {
  const _BarcodeScreen();
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Escanear producto')),
    body: MobileScanner(onDetect: (capture) {
      final code = capture.barcodes.firstOrNull?.rawValue;
      if (code != null && context.mounted) Navigator.pop(context, code);
    }));
}
