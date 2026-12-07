// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../data/local/app_database.dart';
import '../../data/local/caribbean_catalog.dart';
import '../../domain/food/meal.dart';
import 'products_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen(this.db, {this.category = 'Almuerzo', super.key});
  final AppDatabase db;
  final String category;
  @override
  State<CatalogScreen> createState() => _CatalogState();
}

class _CatalogState extends State<CatalogScreen> {
  late final saved = widget.db.templates();
  bool budget = false;
  bool matchesMeal(Meal meal) =>
      (!budget || budgetMeals.contains(meal.title)) &&
      (matches(meal.title) || meal.parts.any((p) => matches(p.name)));
  String query = '';
  String tab = 'Platos';
  String filter = 'Todos';
  bool matches(String name) => searchKey(name).contains(searchKey(query));
  void choose(Meal meal) => Navigator.pop(context, meal);
  Widget tile(Meal meal, {String? subtitle}) => ListTile(
      title: Text(meal.title),
      subtitle: Text(subtitle ?? meal.parts.map((p) => p.name).join(' · ')),
      trailing: const Icon(Icons.add_circle_outline),
      onTap: () => choose(meal));
  Future<void> custom() async {
    var name = '', grams = '100', kcal = '';
    final form = GlobalKey<FormState>();
    final result = await showDialog<Meal>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Alimento propio'),
                content: Form(
                    key: form,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(
                          decoration:
                              const InputDecoration(labelText: 'Alimento'),
                          onChanged: (s) => name = s,
                          maxLength: 100,
                          validator: (s) => s == null || s.trim().isEmpty
                              ? 'Escribe un nombre'
                              : null),
                      for (final field in [
                        'Gramos consumidos',
                        'kcal en esa porción'
                      ])
                        TextFormField(
                            initialValue:
                                field.startsWith('Gramos') ? grams : null,
                            decoration: InputDecoration(labelText: field),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (s) {
                              if (field.startsWith('Gramos')) {
                                grams = s;
                              } else {
                                kcal = s;
                              }
                            },
                            validator: (s) {
                              final n = double.tryParse(
                                  (s ?? '').replaceAll(',', '.'));
                              return n == null ||
                                      !n.isFinite ||
                                      n < 0 ||
                                      n > 10000 ||
                                      (field.startsWith('Gramos') && n == 0)
                                  ? 'Revisa la cantidad'
                                  : null;
                            }),
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () {
                        if (!form.currentState!.validate()) return;
                        final g = double.parse(grams.replaceAll(',', '.')),
                            k = double.parse(kcal.replaceAll(',', '.'));
                        Navigator.pop(
                            ctx,
                            Meal(name.trim(), [
                              Portion(
                                  name.trim(), g, g, k, k, 'Registro manual')
                            ]));
                      },
                      child: const Text('Usar'))
                ]));
    if (result != null && mounted) choose(result);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Elegir alimento')),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            TextField(
                onChanged: (s) => setState(() => query = s),
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Buscar arroz, guineo, salchipapa…')),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              for (final label in ['Platos', 'Ingredientes', 'Mis platos'])
                ChoiceChip(
                    label: Text(label),
                    selected: tab == label,
                    onSelected: (_) => setState(() => tab = label))
            ]),
            const Divider(),
            TextButton.icon(
                onPressed: () async {
                  final item = await Navigator.push<Meal>(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ProductsScreen(widget.db)));
                  if (item != null && mounted) choose(item);
                },
                icon: const Icon(Icons.barcode_reader),
                label: const Text('Buscar o escanear producto empacado')),
            TextButton.icon(
                onPressed: custom,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Ingresar alimento propio')),
            if (tab == 'Platos') ...[
              Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                      label: const Text('Ideas económicas'),
                      selected: budget,
                      onSelected: (v) => setState(() => budget = v))),
              DropdownButton<String>(
                  value: filter,
                  isExpanded: true,
                  items: [
                    for (final group in ['Todos', ...mealTimes])
                      DropdownMenuItem(
                          value: group,
                          child: Text(group == 'Todos'
                              ? 'Todos los momentos del día'
                              : group))
                  ],
                  onChanged: (s) => setState(() => filter = s!)),
              for (final group in {widget.category, ...mealTimes})
                if ((filter == 'Todos' || filter == group) &&
                    (everydayMeals[group] ?? []).any(matchesMeal)) ...[
                  Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(group,
                          style: Theme.of(context).textTheme.titleMedium)),
                  for (final m in everydayMeals[group]!.where(matchesMeal))
                    tile(m)
                ],
              if (!everydayMeals.entries
                  .where((e) => filter == 'Todos' || filter == e.key)
                  .expand((e) => e.value)
                  .any(matchesMeal))
                const ListTile(title: Text('No hay platos con ese nombre.')),
            ],
            if (tab == 'Ingredientes') ...[
              for (final p in ingredients.values.where((p) => matches(p.name)))
                tile(Meal(p.name, [p]), subtitle: p.measure),
              if (!ingredients.values.any((p) => matches(p.name)))
                const ListTile(
                    title: Text('No hay ingredientes con ese nombre.')),
            ],
            if (tab == 'Mis platos')
              FutureBuilder<List<Meal>>(
                  future: saved,
                  builder: (ctx, snap) {
                    if (!snap.hasData) return const LinearProgressIndicator();
                    final hits = snap.data!.where((m) => matches(m.title));
                    return Column(children: [
                      if (hits.isEmpty)
                        const ListTile(
                            title: Text(
                                'Guarda una combinación desde el registro para repetirla aquí.')),
                      for (final m in hits) tile(m)
                    ]);
                  }),
          ]));
}
