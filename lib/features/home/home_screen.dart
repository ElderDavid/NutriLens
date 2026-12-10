// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../data/local/app_database.dart';
import '../../domain/food/meal.dart';
import '../diary/catalog_screen.dart';
import '../diary/meal_editor.dart';
import '../diary/photo_trials.dart';
import '../profile/profile_screen.dart';
import '../weight/weight_screen.dart';
import '../planner/backup_screen.dart';
import '../planner/lists_screen.dart';
import '../planner/recipes_screen.dart';
import '../planner/voice_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.database, super.key});
  final AppDatabase database;
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  List<DiaryMeal> entries = [];
  Map<String, Object?>? profile;
  int tab = 0;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final selected = day;
    final rows = await widget.database.entries(selected);
    final p = await widget.database.readProfile();
    if (mounted && selected == day) {
      setState(() {
        entries = rows;
        profile = p;
        loading = false;
      });
    }
  }

  void selectDay(DateTime value) {
    setState(() {
      day = DateUtils.dateOnly(value);
      entries = [];
      loading = true;
    });
    refresh();
  }

  Future<void> calendar() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: day,
        firstDate: DateTime(2000),
        lastDate: DateTime.now());
    if (picked != null && mounted) selectDay(picked);
  }

  Future<bool> editor(
      {Meal? initial, DiaryMeal? existing, bool startPhoto = false}) async {
    final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => MealEditor(widget.database, day,
                initial: initial, existing: existing, startPhoto: startPhoto)));
    if (changed == true && mounted) await refresh();
    return changed == true;
  }

  Future<void> browse() async {
    final meal = await Navigator.push<Meal>(context,
        MaterialPageRoute(builder: (_) => CatalogScreen(widget.database)));
    if (meal != null && mounted) {
      setState(() => tab = 0);
      await editor(initial: meal);
    }
  }

  Future<void> voice() async {
    final meal = await Navigator.push<Meal>(
        context, MaterialPageRoute(builder: (_) => const VoiceScreen()));
    if (meal != null && mounted) await editor(initial: meal);
  }

  Widget planner() {
    final db = widget.database;
    final items = <({String label, String detail, IconData icon, Widget page})>[
      (
        label: 'Mis recetas',
        detail: 'Ingredientes y porciones',
        icon: Icons.menu_book_outlined,
        page: RecipesScreen(db, day)
      ),
      (
        label: 'Compras',
        detail: 'Productos y cantidades',
        icon: Icons.shopping_basket_outlined,
        page: ShoppingScreen(db)
      ),
      (
        label: 'Hábitos',
        detail: 'Antojos, sueño y actividad',
        icon: Icons.insights_outlined,
        page: HabitsScreen(db, day)
      ),
      (
        label: 'Prueba con báscula',
        detail: 'Comparar la foto con los gramos pesados',
        icon: Icons.balance_outlined,
        page: PhotoTrials(db)
      ),
      (
        label: 'Mis datos',
        detail: 'Copias cifradas y sincronización',
        icon: Icons.folder_outlined,
        page: BackupScreen(db)
      ),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Mi cocina', style: displayTitle),
      for (final item in items)
        Card(
            child: ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text(item.detail),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(
                      context, MaterialPageRoute(builder: (_) => item.page));
                  if (mounted) await refresh();
                }))
    ]);
  }

  Future<void> remove(DiaryMeal e) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('¿Borrar esta comida?'),
                content: Text(e.meal.title),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Borrar'))
                ]));
    if (yes == true) {
      await widget.database.deleteMeal(e.id);
      await refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: const Text('NutriLens',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
                tooltip: 'Perfil y objetivo',
                icon: const Icon(Icons.person_outline),
                onPressed: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              ProfileScreen(database: widget.database)));
                  if (mounted) await refresh();
                })
          ]),
      body: switch (tab) {
        1 => CatalogScreen(widget.database, onSelect: (meal) async {
            final saved = await editor(initial: meal);
            if (saved && mounted) setState(() => tab = 0);
          }),
        2 => WeightScreen(database: widget.database),
        3 => planner(),
        _ => diary(),
      },
      bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.today_outlined), label: 'Diario'),
            NavigationDestination(
                icon: Icon(Icons.restaurant_menu), label: 'Catálogo'),
            NavigationDestination(
                icon: Icon(Icons.monitor_weight_outlined), label: 'Peso'),
            NavigationDestination(
                icon: Icon(Icons.kitchen_outlined), label: 'Mi cocina')
          ]));
  Widget diary() {
    final today = DateUtils.isSameDay(day, DateTime.now());
    final total = Meal('', entries.expand((e) => e.meal.parts).toList());
    final goalLow = profile?['goal_low'], goalHigh = profile?['goal_high'];
    return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 104),
            children: [
              Row(children: [
                IconButton(
                    tooltip: 'Día anterior',
                    onPressed: () =>
                        selectDay(DateTime(day.year, day.month, day.day - 1)),
                    icon: const Icon(Icons.chevron_left)),
                Expanded(
                    child: TextButton.icon(
                        onPressed: calendar,
                        icon:
                            const Icon(Icons.calendar_today_outlined, size: 17),
                        label: Text(
                            '${today ? 'Hoy · ' : ''}${DateFormat('d MMM yyyy', 'es_CO').format(day)}'))),
                IconButton(
                    tooltip: 'Día siguiente',
                    onPressed: today
                        ? null
                        : () => selectDay(
                            DateTime(day.year, day.month, day.day + 1)),
                    icon: const Icon(Icons.chevron_right))
              ]),
              const Text('Mi diario', style: displayTitle),
              const SizedBox(height: 14),
              Card(
                  margin: EdgeInsets.zero,
                  color: leaf,
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Consumo registrado',
                                style: TextStyle(color: Colors.white70)),
                            Text(loading ? '…' : total.calories,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 39,
                                    fontFamily: 'serif')),
                            Text(
                                '${entries.length} ${entries.length == 1 ? 'comida' : 'comidas'} · rango estimado',
                                style: const TextStyle(color: Colors.white)),
                            if (goalLow != null && goalHigh != null)
                              Text(
                                  'Objetivo orientativo · $goalLow–$goalHigh kcal',
                                  style:
                                      const TextStyle(color: Colors.white70)),
                          ]))),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                    onPressed: () => editor(startPhoto: true),
                    icon: const Icon(Icons.camera_alt_outlined),
                    style: FilledButton.styleFrom(
                        backgroundColor: apricot, foregroundColor: ink),
                    label: const Text('Por foto')),
                OutlinedButton.icon(
                    onPressed: browse,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Por catálogo')),
                OutlinedButton.icon(
                    onPressed: voice,
                    icon: const Icon(Icons.mic_none),
                    label: const Text('Por voz')),
              ]),
              const SizedBox(height: 24),
              Text(today ? 'Comidas de hoy' : 'Comidas del día',
                  style: sectionTitle),
              if (loading)
                const LinearProgressIndicator()
              else if (entries.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                        'Aún no hay comidas en este día. Elige foto o catálogo para registrar la primera.')),
              for (final group in {
                ...mealTimes,
                ...entries.map((e) => e.category)
              })
                if (entries.any((e) => e.category == group)) ...[
                  Padding(
                      padding: const EdgeInsets.fromLTRB(4, 18, 4, 4),
                      child: Text(group,
                          style: Theme.of(context).textTheme.titleLarge)),
                  for (final e in entries.where((e) => e.category == group))
                    Card(
                        child: ListTile(
                            title: Text(e.meal.title),
                            onTap: () => editor(existing: e),
                            subtitle: Text(
                                '${e.meal.calories} · ${DateFormat('HH:mm').format(e.time)}\n${e.meal.parts.map((p) => p.name).join(', ')}'),
                            trailing: PopupMenuButton<String>(
                                tooltip: 'Opciones de ${e.meal.title}',
                                onSelected: (action) {
                                  if (action == 'repeat') {
                                    editor(initial: e.meal);
                                  } else {
                                    remove(e);
                                  }
                                },
                                itemBuilder: (_) => const [
                                      PopupMenuItem(
                                          value: 'repeat',
                                          child: Text('Repetir comida')),
                                      PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Borrar comida')),
                                    ]))),
                ],
            ]));
  }
}
