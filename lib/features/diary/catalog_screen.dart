// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../data/local/app_database.dart';
import '../../data/local/caribbean_catalog.dart';
import '../../domain/food/meal.dart';
import 'products_screen.dart';
import '../../core/theme.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen(this.db,
      {this.category = 'Almuerzo', this.onSelect, super.key});
  final AppDatabase db;
  final String category;
  final ValueChanged<Meal>? onSelect;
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
  void choose(Meal meal) {
    final select = widget.onSelect;
    if (select == null) {
      Navigator.pop(context, meal);
    } else {
      select(meal);
    }
  }

  Future<void> products() async {
    final food = await Navigator.push<Meal>(
        context, MaterialPageRoute(builder: (_) => ProductsScreen(widget.db)));
    if (food != null && mounted) choose(food);
  }

  Widget featured(Meal meal) => Card(
      clipBehavior: Clip.antiAlias,
      color: leaf,
      child: InkWell(
          onTap: () => choose(meal),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Image.asset('assets/arroz_fideos.webp',
                height: 142, fit: BoxFit.cover, excludeFromSemantics: true),
            Padding(
                padding: const EdgeInsets.all(14),
                child: Text(meal.title,
                    style: sectionTitle.copyWith(
                        color: Colors.white, fontSize: 23))),
          ])));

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
      appBar: widget.onSelect == null
          ? AppBar(title: const Text('Catálogo'))
          : null,
      body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            Row(children: [
              const Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Cocina de La Guajira'),
                    Text('¿Qué comiste?', style: displayTitle)
                  ])),
              PopupMenuButton<String>(
                  tooltip: 'Más formas de registrar',
                  onSelected: (action) {
                    if (action == 'barcode') {
                      products();
                    } else {
                      custom();
                    }
                  },
                  itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'barcode',
                            child: Text('Buscar o escanear producto empacado')),
                        PopupMenuItem(
                            value: 'custom',
                            child: Text('Ingresar alimento propio')),
                      ])
            ]),
            const SizedBox(height: 14),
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
            if (tab == 'Platos') ...[
              Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                        label: const Text('Económicos'),
                        selected: budget,
                        onSelected: (v) => setState(() => budget = v)),
                    DropdownButton<String>(
                        value: filter,
                        items: [
                          for (final group in ['Todos', ...mealTimes])
                            DropdownMenuItem(
                                value: group,
                                child: Text(
                                    group == 'Todos' ? 'Todo el día' : group))
                        ],
                        onChanged: (s) => setState(() => filter = s!)),
                  ]),
              for (final group in {widget.category, ...mealTimes})
                if ((filter == 'Todos' || filter == group) &&
                    (everydayMeals[group] ?? []).any(matchesMeal)) ...[
                  Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(group,
                          style: Theme.of(context).textTheme.titleMedium)),
                  for (final m in everydayMeals[group]!.where(matchesMeal))
                    if (m == everydayMeals['Almuerzo']!.first)
                      featured(m)
                    else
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
