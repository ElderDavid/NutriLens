// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../data/local/app_database.dart';
import '../../domain/food/meal.dart';
import '../diary/catalog_screen.dart';
import '../diary/meal_editor.dart';
import 'forms.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen(this.db, this.day, {super.key});
  final AppDatabase db;
  final DateTime day;
  @override
  State<RecipesScreen> createState() => _RecipesState();
}

class _RecipesState extends State<RecipesScreen> {
  late Future<List<Recipe>> rows = widget.db.recipes();
  void reload() {
    if (mounted) setState(() => rows = widget.db.recipes());
  }

  Future<void> edit([Recipe? recipe]) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => RecipeEditor(widget.db, recipe)));
    reload();
  }

  Future<void> use(Recipe r, bool shop) async {
    final fields = await askFields(
        context,
        shop ? 'Añadir a compras' : 'Registrar receta',
        [
          const Field('Porciones', value: '1', min: 0.1, max: 100),
        ],
        action: shop ? 'Añadir' : 'Revisar');
    if (fields == null || !mounted) return;
    final n = decimal(fields.first)!;
    if (shop) {
      await widget.db.buyRecipe(r, n);
      if (mounted) message(context, 'Ingredientes añadidos a Compras.');
    } else {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => MealEditor(widget.db, widget.day,
                  initial: r.forServings(n))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Mis recetas')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: edit,
          icon: const Icon(Icons.add),
          label: const Text('Crear receta')),
      body: FutureBuilder(
          future: rows,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  if (snapshot.data!.isEmpty)
                    const Text(
                        'Guarda lo que lleva una olla o una bandeja completa. Indica cuántas porciones salen para registrar solo lo que comiste.'),
                  for (final r in snapshot.data!)
                    Card(
                        child: ExpansionTile(
                            title: Text(r.meal.title),
                            subtitle: Text(
                                '${r.servings} porciones · ${r.forServings(1).calories} por porción'),
                            childrenPadding: const EdgeInsets.all(12),
                            expandedCrossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                          for (final p in r.meal.parts)
                            Text('${p.name} · ${quantity(p.grams)} g'),
                          if (r.instructions.isNotEmpty)
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child: Text(r.instructions)),
                          Wrap(spacing: 8, children: [
                            FilledButton(
                                onPressed: () => use(r, false),
                                child: const Text('Registrar porción')),
                            OutlinedButton(
                                onPressed: () => use(r, true),
                                child: const Text('Añadir a compras')),
                            TextButton(
                                onPressed: () => edit(r),
                                child: const Text('Editar')),
                            TextButton(
                                onPressed: () async {
                                  if (await confirm(context, '¿Borrar receta?',
                                      r.meal.title)) {
                                    await widget.db.db.delete('recipes',
                                        where: 'id=?', whereArgs: [r.id]);
                                    reload();
                                  }
                                },
                                child: const Text('Borrar')),
                          ])
                        ])),
                ]);
          }));
}

class RecipeEditor extends StatefulWidget {
  const RecipeEditor(this.db, this.recipe, {super.key});
  final AppDatabase db;
  final Recipe? recipe;
  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  late String title = widget.recipe?.meal.title ?? '',
      instructions = widget.recipe?.instructions ?? '';
  late String servings = (widget.recipe?.servings ?? 1).toString();
  late final parts = [...?widget.recipe?.meal.parts];
  final form = GlobalKey<FormState>();
  bool busy = false;
  Future<void> pick() async {
    final meal = await Navigator.push<Meal>(
        context, MaterialPageRoute(builder: (_) => CatalogScreen(widget.db)));
    if (meal != null && mounted) setState(() => parts.addAll(meal.parts));
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (parts.isEmpty) {
      message(context, 'Añade al menos un ingrediente.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.db.saveRecipe(Recipe(Meal(title.trim(), parts),
          int.parse(servings.trim()), instructions.trim(),
          id: widget.recipe?.id));
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title:
              Text(widget.recipe == null ? 'Crear receta' : 'Editar receta')),
      body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            TextFormField(
                initialValue: title,
                maxLength: 120,
                decoration:
                    const InputDecoration(labelText: 'Nombre de la receta'),
                onChanged: (s) => title = s,
                validator: (s) =>
                    (s ?? '').trim().isEmpty ? 'Escribe un nombre' : null),
            TextFormField(
                initialValue: servings,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Porciones que salen'),
                onChanged: (s) => setState(() => servings = s),
                validator: (s) {
                  final n = int.tryParse((s ?? '').trim());
                  return n == null || n < 1 || n > 100
                      ? 'Elige de 1 a 100'
                      : null;
                }),
            const SizedBox(height: 16),
            Text('Ingredientes de toda la receta',
                style: Theme.of(context).textTheme.titleLarge),
            for (final (i, p) in parts.indexed)
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.name),
                  subtitle: Text('${quantity(p.grams)} g · tocar para ajustar'),
                  onTap: () async {
                    final result = await askFields(context, p.name, [
                      Field('Gramos en toda la receta',
                          value: quantity(p.grams), min: 0.1, max: 100000)
                    ]);
                    if (result != null && mounted) {
                      setState(
                          () => parts[i] = p.atGrams(decimal(result.first)!));
                    }
                  },
                  trailing: IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Quitar ingrediente',
                      onPressed: () => setState(() => parts.removeAt(i)))),
            OutlinedButton.icon(
                onPressed: pick,
                icon: const Icon(Icons.add),
                label: const Text('Añadir ingrediente o plato')),
            if (parts.isNotEmpty && (int.tryParse(servings) ?? 0) > 0)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                      '${Recipe(Meal(title, parts), int.parse(servings), instructions).forServings(1).calories} estimadas por porción')),
            TextFormField(
                initialValue: instructions,
                maxLength: 2000,
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Preparación (opcional)'),
                onChanged: (s) => instructions = s),
            FilledButton(
                onPressed: busy ? null : save,
                child: const Text('Guardar receta')),
          ])));
}
