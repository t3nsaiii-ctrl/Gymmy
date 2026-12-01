import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'food.dart';
import 'program.dart';
import 'store.dart';
import 'theme.dart';

String _n(double v) => v.round().toString();
String _g(double v) => v >= 10
    ? v.round().toString()
    : (v * 10).round() / 10 == v.roundToDouble()
    ? v.round().toString()
    : v.toStringAsFixed(1);
double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// Food tab: today's calories and macros, meals, quick add and the week.
class FoodPage extends StatefulWidget {
  final AppStore store;
  final Programs progs;
  const FoodPage({super.key, required this.store, required this.progs});
  @override
  State<FoodPage> createState() => _FoodPageState();
}

class _FoodPageState extends State<FoodPage> {
  DateTime _day = DateTime.now();
  FoodStore get food => widget.store.food;
  String get _key => dayKey(_day);

  bool _isToday(DateTime d) => dayKey(d) == dayKey(DateTime.now());

  /// A training day: a program workout finished or started that day, or a free-log workout.
  bool _training(String key) {
    if (widget.store.workoutFor(key).isNotEmpty) return true;
    for (final p in widget.progs.all) {
      for (final l in p.logs.values) {
        if (l.completed == key) return true;
        final st = l.started;
        if (st != null &&
            dayKey(DateTime.fromMillisecondsSinceEpoch(st)) == key)
          return true;
      }
    }
    return false;
  }

  double _targetFor(String key) =>
      food.targets.kcal + (_training(key) ? food.targets.trainingExtra : 0);

  Future<void> _add(int meal) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => AddFoodPage(store: widget.store, day: _key, meal: meal),
    ),
  );

  int get _defaultMeal {
    final h = DateTime.now().hour;
    if (!_isToday(_day)) return 3;
    if (h < 11) return 0;
    if (h < 15) return 1;
    if (h < 17) return 3;
    return 2;
  }

  Future<void> _logRef(String ref) async {
    if (ref.startsWith('recipe:')) {
      final r = food.recipeById(ref.substring(7));
      if (r == null) return;
      final res = await showAmountSheet(
        context,
        recipe: r,
        meal: _defaultMeal,
        initial: food.lastAmount(ref),
      );
      if (res != null) food.logRecipe(_key, res.meal, r, res.amount);
    } else {
      final f = food.foodById(ref);
      if (f == null) return;
      final res = await showAmountSheet(
        context,
        food: f,
        meal: _defaultMeal,
        initial: food.lastAmount(ref),
      );
      if (res != null) {
        food.logFood(
          _key,
          res.meal,
          f,
          res.amount,
          portion: res.portion,
          portionAmount: res.portionAmount,
        );
      }
    }
  }

  Future<void> _edit(FoodEntry e) async {
    if (e.ref == null) {
      final r = await showQuickAddSheet(context, meal: e.meal, entry: e);
      if (r == null) return;
      if (r.delete) {
        food.removeEntry(_key, e);
      } else {
        e
          ..name = r.name.isEmpty ? 'Quick add' : r.name
          ..meal = r.meal
          ..macros = r.macros;
        food.updateEntry();
      }
      return;
    }
    final recipe = e.servings && e.ref!.startsWith('recipe:')
        ? food.recipeById(e.ref!.substring(7))
        : null;
    final f = e.servings ? null : food.foodById(e.ref!);
    final res = await showAmountSheet(
      context,
      food: f,
      recipe: recipe,
      fallbackName: e.name,
      // If the food or recipe has gone, scale what was logged.
      fallbackPerUnit: e.amount > 0 ? e.macros * (1 / e.amount) : null,
      servings: e.servings,
      unitHint: e.unit,
      meal: e.meal,
      initial: e.amount,
      initialPortion: e.portion,
      initialPortionAmount: e.portionAmount,
      editing: true,
    );
    if (res == null) return;
    if (res.delete) {
      food.removeEntry(_key, e);
      return;
    }
    final per = recipe != null
        ? recipe.perServing
        : f != null
        ? f.per100 * 0.01
        : e.macros * (1 / (e.amount == 0 ? 1 : e.amount));
    e
      ..meal = res.meal
      ..amount = res.amount
      ..portion = res.portion
      ..portionAmount = res.portionAmount
      ..macros = per * res.amount;
    food.updateEntry();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([food, widget.store, ...widget.progs.all]),
      builder: (context, _) {
        final total = food.totalFor(_key);
        final target = _targetFor(_key);
        final training = _training(_key);
        final entries = food.entriesFor(_key);
        final refs = food.frequentRefs();
        final title = _isToday(_day)
            ? 'Today'
            : dayKey(_day) ==
                  dayKey(DateTime.now().subtract(const Duration(days: 1)))
            ? 'Yesterday'
            : DateFormat('EEE d MMM').format(_day);
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 4,
            title: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => setState(
                    () => _day = _day.subtract(const Duration(days: 1)),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
                if (!_isToday(_day))
                  IconButton(
                    tooltip: 'Next day',
                    onPressed: () => setState(
                      () => _day = _day.add(const Duration(days: 1)),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Recipes',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RecipesPage(store: widget.store),
                  ),
                ),
                icon: const Icon(Icons.menu_book_outlined),
              ),
              IconButton(
                tooltip: 'Daily targets',
                onPressed: () => showTargetsSheet(context, widget.store),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => _add(_defaultMeal),
            icon: const Icon(Icons.add),
            label: const Text('Add food'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            children: [
              if (!food.targetsSet)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: C.steel,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      leading: const Icon(Icons.flag_outlined, color: C.green),
                      title: const Text('Set your daily targets'),
                      subtitle: const Text(
                        'Calories and protein to aim for each day',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showTargetsSheet(context, widget.store),
                    ),
                  ),
                ),
              _DayCard(
                total: total,
                target: target,
                targets: food.targets,
                training: training,
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      backgroundColor: C.red,
                      avatar: const Icon(
                        Icons.bolt,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Quick add',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () async {
                        final r = await showQuickAddSheet(
                          context,
                          meal: _defaultMeal,
                        );
                        if (r != null)
                          food.quickAdd(_key, r.meal, r.name, r.macros);
                      },
                    ),
                    for (final ref in refs) ...[
                      const SizedBox(width: 6),
                      ActionChip(
                        label: Text(
                          _chipName(ref, refs),
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => _logRef(ref),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: C.mat,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                child: Column(
                  children: [
                    for (var m = 0; m < meals.length; m++) ...[
                      if (m > 0) const Divider(height: 1, color: C.steel),
                      _MealSection(
                        meal: m,
                        entries: entries.where((e) => e.meal == m).toList(),
                        onAdd: () => _add(m),
                        onTap: _edit,
                      ),
                    ],
                  ],
                ),
              ),
              _WeekCard(store: widget.store, day: _day, targetFor: _targetFor),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Search a food, scan a barcode, or use Quick add for just calories and protein.',
                    style: tt.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _refName(String ref) {
    if (ref.startsWith('recipe:'))
      return food.recipeById(ref.substring(7))?.name ?? '';
    return food.foodById(ref)?.name ?? '';
  }

  /// Short chip text: the food's short name, or its detail when two chips would read the same
  /// (e.g. two lattes -> "Single shot & skim cow's milk").
  String _chipName(String ref, List<String> refs) {
    final me = splitFoodName(_refName(ref));
    final clash = refs
        .where((r) => r != ref && splitFoodName(_refName(r)).title == me.title)
        .isNotEmpty;
    final t = clash && me.detail.isNotEmpty ? me.detail : me.title;
    return t.length > 24 ? '${t.substring(0, 23)}…' : t;
  }
}

class _DayCard extends StatelessWidget {
  final Macros total;
  final double target;
  final FoodTargets targets;
  final bool training;
  const _DayCard({
    required this.total,
    required this.target,
    required this.targets,
    required this.training,
  });
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final left = target - total.kcal;
    final over = left < 0;
    Widget bar(
      String label,
      double v,
      double t,
      Color c, {
      bool main = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: main
                      ? tt.labelLarge
                      : tt.labelMedium?.copyWith(color: C.dust),
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: _n(v), style: numeral(main ? 17 : 15)),
                    TextSpan(
                      text: ' / ${_n(t)} g',
                      style: tt.labelMedium?.copyWith(color: C.dust),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: t <= 0 ? 0 : (v / t).clamp(0.0, 1.0),
              minHeight: main ? 9 : 7,
              color: c,
              backgroundColor: C.steel,
            ),
          ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            height: 116,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: target <= 0
                        ? 0
                        : (total.kcal / target).clamp(0.0, 1.0),
                    strokeWidth: 11,
                    strokeCap: StrokeCap.round,
                    color: over ? C.red : C.green,
                    backgroundColor: C.steel,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(child: Text(_n(left.abs()), style: numeral(30))),
                    Text(
                      over ? 'kcal over' : 'kcal left',
                      style: tt.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${_n(total.kcal)} of ${_n(target)} kcal${training ? ', training day' : ''}',
                    style: tt.labelMedium?.copyWith(color: C.dust),
                  ),
                ),
                bar(
                  'Protein',
                  total.protein,
                  targets.protein,
                  C.red,
                  main: true,
                ),
                bar('Carbs', total.carbs, targets.carbs, C.yellow),
                bar('Fat', total.fat, targets.fat, C.blue),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MealSection extends StatelessWidget {
  final int meal;
  final List<FoodEntry> entries;
  final VoidCallback onAdd;
  final ValueChanged<FoodEntry> onTap;
  const _MealSection({
    required this.meal,
    required this.entries,
    required this.onAdd,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final kcal = entries.fold(0.0, (a, e) => a + e.macros.kcal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(meals[meal], style: tt.titleSmall)),
            if (entries.isNotEmpty)
              Text('${_n(kcal)} kcal', style: numeral(16, w: FontWeight.w600)),
            IconButton(
              tooltip: 'Add to ${meals[meal]}',
              onPressed: onAdd,
              icon: const Icon(
                Icons.add_circle_outline,
                color: C.dust,
                size: 22,
              ),
            ),
          ],
        ),
        for (final e in entries)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onTap(e),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          splitFoodName(e.name).title,
                          style: tt.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            e.amountLabel,
                            if (splitFoodName(e.name).detail.isNotEmpty)
                              splitFoodName(e.name).detail,
                            '${_g(e.macros.protein)} g protein',
                          ].join(' · '),
                          style: tt.labelSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _n(e.macros.kcal),
                    style: tt.bodyMedium?.copyWith(color: C.dust),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Last 7 days of calories against target, the weight change, and the maintenance estimate.
class _WeekCard extends StatelessWidget {
  final AppStore store;
  final DateTime day;
  final double Function(String) targetFor;
  const _WeekCard({
    required this.store,
    required this.day,
    required this.targetFor,
  });
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final food = store.food;
    final days = [for (var i = 6; i >= 0; i--) day.subtract(Duration(days: i))];
    final kcals = [for (final d in days) food.totalFor(dayKey(d)).kcal];
    final logged = kcals.where((k) => k > 0).toList();
    if (logged.isEmpty) return const SizedBox.shrink();
    final avg = logged.reduce((a, b) => a + b) / logged.length;
    final avgTarget =
        days.map((d) => targetFor(dayKey(d))).reduce((a, b) => a + b) / 7;
    final top = math.max(kcals.reduce(math.max), avgTarget) * 1.1;

    // weight now vs a week earlier (latest weigh-in in each window)
    double? latestIn(DateTime from, DateTime to) {
      double? v;
      String? best;
      store.weights.forEach((k, w) {
        final d = parseDay(k);
        if (d.isBefore(from) || d.isAfter(to)) return;
        if (best == null || k.compareTo(best!) > 0) {
          best = k;
          v = w;
        }
      });
      return v;
    }

    final end = DateTime(day.year, day.month, day.day);
    final now = latestIn(end.subtract(const Duration(days: 6)), end);
    final before = latestIn(
      end.subtract(const Duration(days: 13)),
      end.subtract(const Duration(days: 7)),
    );
    final change = now != null && before != null ? now - before : null;
    final maint = food.maintenance(store.weights, today: end);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Last 7 days', style: tt.titleSmall)),
              Text(
                'avg ${NumberFormat('#,###').format(avg.round())} kcal'
                '${change == null ? '' : ', ${change >= 0 ? '+' : '−'}${fmtKg(change.abs())} kg'}',
                style: tt.labelMedium?.copyWith(color: C.dust),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 70 * (1 - avgTarget / top),
                    child: Container(
                      height: 1,
                      color: C.dust.withValues(alpha: 0.5),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Container(
                              height: math.max(3, 70 * kcals[i] / top),
                              decoration: BoxDecoration(
                                color: kcals[i] == 0
                                    ? C.steel
                                    : kcals[i] >
                                          targetFor(dayKey(days[i])) * 1.05
                                    ? C.red.withValues(alpha: 0.8)
                                    : i == 6
                                    ? C.green
                                    : C.rim,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final d in days)
                Expanded(
                  child: Text(
                    DateFormat('E').format(d).substring(0, 1),
                    textAlign: TextAlign.center,
                    style: tt.labelSmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            maint == null
                ? 'Log your food and weigh in most days for 2 weeks, and Gymmy will estimate the calories you maintain at.'
                : 'Your weight trend says you maintain at about ${NumberFormat('#,###').format(maint)} kcal.',
            style: tt.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Adding food: search, scan, recent, everyday foods, recipes
// ---------------------------------------------------------------------------

/// Search and add a food. With [pickOnly] it returns an [Ingredient] instead of logging
/// (used by the recipe editor).
class AddFoodPage extends StatefulWidget {
  final AppStore store;
  final String day;
  final int meal;
  final bool pickOnly;
  const AddFoodPage({
    super.key,
    required this.store,
    required this.day,
    required this.meal,
    this.pickOnly = false,
  });
  @override
  State<AddFoodPage> createState() => _AddFoodPageState();
}

class _AddFoodPageState extends State<AddFoodPage> {
  final _q = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<Food> _online = [];
  int _searchId = 0;
  FoodStore get food => widget.store.food;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {});
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 3) {
      setState(() {
        _online = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    // Search once you pause typing (Open Food Facts limits searches to ~10 a minute).
    _debounce = Timer(
      const Duration(milliseconds: 1200),
      () => _searchOnline(q),
    );
  }

  String? _lastQuery;

  Future<void> _searchOnline(String q, {bool retry = false}) async {
    if (!retry && q == _lastQuery && _error == null) return;
    _lastQuery = q;
    final id = ++_searchId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await OpenFoodFacts.search(q);
      if (!mounted || id != _searchId) return;
      setState(() {
        _online = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _searchId) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _pick(Food f) async {
    final res = await showAmountSheet(
      context,
      food: f,
      meal: widget.meal,
      showMeal: !widget.pickOnly,
      initial: food.lastAmount(f.id),
      action: widget.pickOnly ? 'Add to recipe' : null,
    );
    if (res == null || !mounted) return;
    if (widget.pickOnly) {
      food.remember(f);
      Navigator.pop(context, Ingredient(f, res.amount));
    } else {
      food.logFood(
        widget.day,
        res.meal,
        f,
        res.amount,
        portion: res.portion,
        portionAmount: res.portionAmount,
      );
      Navigator.pop(context);
      _toast('Added ${splitFoodName(f.name).title} to ${meals[res.meal]}');
    }
  }

  Future<void> _pickRecipe(Recipe r) async {
    final res = await showAmountSheet(
      context,
      recipe: r,
      meal: widget.meal,
      initial: food.lastAmount('recipe:${r.id}'),
    );
    if (res == null || !mounted) return;
    food.logRecipe(widget.day, res.meal, r, res.amount);
    Navigator.pop(context);
    _toast('Added ${r.name} to ${meals[res.meal]}');
  }

  void _toast(String m) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(content: Text(m), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (code == null || !mounted) return;
    // Already saved (works offline)?
    for (final f in food.saved) {
      if (f.barcode == code) return _pick(f);
    }
    setState(() => _loading = true);
    Food? f;
    String? err;
    try {
      f = await OpenFoodFacts.barcode(code);
    } catch (e) {
      err = e.toString();
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (f != null) return _pick(f);
    final add = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          err == null ? 'Not in the food database' : "Couldn't look it up",
        ),
        content: Text(
          err ??
              'Barcode $code has no nutrition info in Open Food Facts yet. '
                  'Add it from the label and Gymmy will remember it next time you scan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add from label'),
          ),
        ],
      ),
    );
    if (add == true && mounted) _create(barcode: code);
  }

  Future<void> _create({String? barcode}) async {
    final f = await showCustomFoodSheet(
      context,
      barcode: barcode,
      name: _q.text.trim(),
    );
    if (f == null || !mounted) return;
    food.remember(f);
    _pick(f);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final q = _q.text.trim();
    final words = q
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    final recipes = widget.pickOnly
        ? <Recipe>[]
        : food.recipes
              .where((r) => words.every(r.name.toLowerCase().contains))
              .toList();
    final saved = q.isEmpty
        ? food.saved.take(20).toList()
        : savedMatches(food, q);
    final australian = afcdMatches(q, skip: saved.map((f) => f.id).toSet());
    final localIds = {
      ...saved.map((f) => f.id),
      ...australian.map((f) => f.id),
    };
    final online = _online.where((f) => !localIds.contains(f.id)).toList();

    Widget section(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
      child: Text(t, style: tt.labelMedium?.copyWith(color: C.dust)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickOnly ? 'Add ingredient' : 'Add to ${meals[widget.meal]}',
        ),
        actions: [
          IconButton(
            tooltip: 'Scan a barcode',
            onPressed: _scan,
            icon: const Icon(Icons.qr_code_scanner),
          ),
        ],
      ),
      body: SideSafe(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _q,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _changed,
                onSubmitted: (v) {
                  _debounce?.cancel();
                  if (v.trim().length >= 2) _searchOnline(v.trim());
                },
                decoration: InputDecoration(
                  hintText: 'Search foods, e.g. chobani yoghurt',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _q.clear();
                            _changed('');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.qr_code_scanner, size: 16),
                    label: const Text('Scan barcode'),
                    onPressed: _scan,
                  ),
                  const SizedBox(width: 6),
                  if (!widget.pickOnly) ...[
                    ActionChip(
                      avatar: const Icon(Icons.bolt, size: 16),
                      label: const Text('Quick add'),
                      onPressed: () async {
                        final r = await showQuickAddSheet(
                          context,
                          meal: widget.meal,
                        );
                        if (r == null || !context.mounted) return;
                        food.quickAdd(widget.day, r.meal, r.name, r.macros);
                        Navigator.pop(context);
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                  ActionChip(
                    avatar: const Icon(Icons.edit_note, size: 16),
                    label: const Text('Create food'),
                    onPressed: () => _create(),
                  ),
                ],
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
                children: [
                  if (recipes.isNotEmpty) ...[
                    section('Your recipes'),
                    for (final r in recipes)
                      _FoodTile(
                        title: r.name,
                        meta:
                            '1 serving · ${_g(r.perServing.protein)} g protein',
                        kcal: _n(r.perServing.kcal),
                        icon: Icons.menu_book_outlined,
                        onTap: () => _pickRecipe(r),
                      ),
                  ],
                  if (saved.isNotEmpty) ...[
                    section(q.isEmpty ? 'Recent' : 'Your foods'),
                    for (final f in saved) _foodTile(f),
                  ],
                  if (australian.isNotEmpty) ...[
                    section('Australian foods'),
                    for (final f in australian.take(q.length < 3 ? 8 : 25))
                      _foodTile(f),
                  ],
                  if (q.length >= 3) ...[
                    section('Packaged products (Open Food Facts)'),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(_error!, style: tt.bodySmall)),
                            TextButton(
                              onPressed: () => _searchOnline(q, retry: true),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    else if (_loading && online.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('Searching…', style: tt.bodySmall),
                      )
                    else if (online.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          'No matches. Try fewer words, scan the barcode, or create the food.',
                          style: tt.bodySmall,
                        ),
                      )
                    else
                      for (final f in online.take(30)) _foodTile(f),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
                    child: Text(
                      'Australian foods: $afcdCredit. Packaged products: Open Food Facts.',
                      style: tt.labelSmall?.copyWith(
                        color: C.dust.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _foodTile(Food f) => foodTile(f, () => _pick(f));
}

/// A food in a list: short name, detail, and calories for its usual portion (or per 100 g).
Widget foodTile(Food f, VoidCallback onTap) {
  final names = f.brand.isEmpty
      ? splitFoodName(f.name)
      : (title: f.name, detail: '');
  final usual = f.usualAmount;
  final portion = usual == null
      ? null
      : f.portions
                .where((p) => p.$2 == usual)
                .map((p) => portionName(p.$1))
                .firstOrNull ??
            'serving';
  final m = usual == null ? f.per100 : f.forGrams(usual);
  return _FoodTile(
    title: names.title,
    detail: names.detail,
    tag: f.brand,
    meta: usual == null
        ? '${_g(f.per100.protein)} g protein · per 100 ${f.unit}'
        : '1 $portion (${_g(usual)} ${f.unit}) · ${_g(m.protein)} g protein',
    kcal: _n(m.kcal),
    onTap: onTap,
  );
}

class _FoodTile extends StatelessWidget {
  final String title;
  final String detail; // grey second line
  final String
  meta; // small third line, e.g. "1 banana, medium (127 g) · 1.8 g protein"
  final String? tag; // brand
  final String kcal;
  final IconData? icon;
  final VoidCallback onTap;
  const _FoodTile({
    required this.title,
    this.detail = '',
    required this.meta,
    required this.kcal,
    required this.onTap,
    this.tag,
    this.icon,
  });
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: C.steel, width: 0.5)),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: C.dust),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: title, style: tt.titleSmall),
                        if (tag != null && tag!.isNotEmpty)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: C.steel,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(tag!, style: tt.labelSmall),
                            ),
                          ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: tt.bodySmall?.copyWith(
                        color: C.chalk.withValues(alpha: 0.75),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  Text(
                    meta,
                    style: tt.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(kcal, style: numeral(20, w: FontWeight.w600)),
                Text('kcal', style: tt.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Barcode scanner
// ---------------------------------------------------------------------------

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _c = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _done = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Scan a barcode'),
        actions: [
          IconButton(
            tooltip: 'Torch',
            onPressed: () => _c.toggleTorch(),
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ],
      ),
      body: SideSafe(
        child: Stack(
          alignment: Alignment.center,
          children: [
            MobileScanner(
              controller: _c,
              onDetect: (capture) {
                if (_done) return;
                for (final b in capture.barcodes) {
                  final v = b.rawValue;
                  if (v != null && RegExp(r'^\d{6,14}$').hasMatch(v)) {
                    _done = true;
                    HapticFeedback.mediumImpact();
                    Navigator.pop(context, v);
                    return;
                  }
                }
              },
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? 'Gymmy needs the camera to scan barcodes. Allow camera access in your phone settings.'
                        : "The camera couldn't start. Close other apps using it and try again.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: Container(
                width: 280,
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const Positioned(
              bottom: 48,
              child: Text(
                'Line the barcode up in the box',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheets: amount, quick add, custom food, targets
// ---------------------------------------------------------------------------

typedef AmountResult = ({
  double amount,
  int meal,
  bool delete,
  String? portion,
  double? portionAmount,
});

class _MealPicker extends StatelessWidget {
  final int meal;
  final ValueChanged<int> onChanged;
  const _MealPicker({required this.meal, required this.onChanged});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<int>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        for (var i = 0; i < meals.length; i++)
          ButtonSegment(
            value: i,
            label: FittedBox(child: Text(meals[i])),
          ),
      ],
      selected: {meal},
      onSelectionChanged: (s) => onChanged(s.first),
    ),
  );
}

/// How much of a food (grams) or recipe (servings), and which meal.
Future<AmountResult?> showAmountSheet(
  BuildContext context, {
  Food? food,
  Recipe? recipe,
  String? fallbackName,
  Macros? fallbackPerUnit,
  bool servings = false,
  required int meal,
  bool showMeal = true,
  double? initial,
  String? initialPortion,
  double? initialPortionAmount,
  bool editing = false,
  String? action,
  String unitHint = 'g',
}) {
  return showModalBottomSheet<AmountResult>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AmountSheet(
      food: food,
      recipe: recipe,
      fallbackName: fallbackName,
      fallbackPerUnit: fallbackPerUnit,
      servings: servings,
      meal: meal,
      showMeal: showMeal,
      initial: initial,
      initialPortion: initialPortion,
      initialPortionAmount: initialPortionAmount,
      editing: editing,
      action: action,
      unitHint: unitHint,
    ),
  );
}

/// The amount sheet. A real State, so the chosen portion and typed grams survive rebuilds
/// (e.g. when the keyboard opens and the screen resizes).
class _AmountSheet extends StatefulWidget {
  final Food? food;
  final Recipe? recipe;
  final String? fallbackName;
  final Macros? fallbackPerUnit;
  final bool servings;
  final int meal;
  final bool showMeal;
  final double? initial;
  final String? initialPortion;
  final double? initialPortionAmount;
  final bool editing;
  final String? action;
  final String unitHint;
  const _AmountSheet({
    this.food,
    this.recipe,
    this.fallbackName,
    this.fallbackPerUnit,
    required this.servings,
    required this.meal,
    required this.showMeal,
    this.initial,
    this.initialPortion,
    this.initialPortionAmount,
    required this.editing,
    this.action,
    required this.unitHint,
  });
  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final Food? food = widget.food;
  late final Recipe? recipe = widget.recipe;
  late final bool isServings = recipe != null || widget.servings;
  late final String unit = food?.unit ?? widget.unitHint;
  late final List<(String, double)> portions;
  (String, double)? portion;
  double count = 1;
  late final TextEditingController c;
  late int m = widget.meal;

  @override
  void initState() {
    super.initState();
    final food = this.food;
    // Portions you can count: the food's own (FSANZ measures), its label serving, or cup sizes for drinks.
    portions = [
      if (food != null) ...[
        for (final p in food.portions.where((p) => p.$2 == food.usualAmount))
          (portionName(p.$1), p.$2),
        for (final p in food.portions.where((p) => p.$2 != food.usualAmount))
          (portionName(p.$1), p.$2),
        if (food.servingG != null) ('serving', food.servingG!),
        if (food.portions.isEmpty && food.ml) ...[
          ('small cup', 250.0),
          ('regular cup', 350.0),
          ('large cup', 450.0),
        ],
      ],
    ];
    final initial = widget.initial;
    // Start on the usual portion (e.g. 1 medium banana) unless editing something else.
    if (!isServings) {
      final ip = widget.initialPortion, ipa = widget.initialPortionAmount;
      if (ip != null && ipa != null && ipa > 0) {
        portion = (ip, ipa);
        count = ((initial ?? ipa) / ipa * 2).round() / 2;
      } else if (initial == null && portions.isNotEmpty) {
        final usual = food?.usualAmount;
        portion = portions.firstWhere(
          (p) => p.$2 == usual,
          orElse: () => portions.first,
        );
        if (food?.ml == true && usual == null)
          portion = portions[1 < portions.length ? 1 : 0]; // regular cup
      }
    }
    final p = portion;
    final start =
        initial ??
        (isServings
            ? 1
            : (p != null ? p.$2 * count : (food?.ml == true ? 250 : 100)));
    c = TextEditingController(text: _g(start));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void set(VoidCallback f) => setState(f);

  @override
  Widget build(BuildContext ctx) {
    final food = this.food;
    final recipe = this.recipe;

    final tt = Theme.of(ctx).textTheme;
    final amount = _num(c.text) ?? 0;
    final macros = recipe != null
        ? recipe.perServing * amount
        : food != null
        ? food.forGrams(amount)
        : (widget.fallbackPerUnit ?? Macros.zero) * amount;
    final names = recipe != null
        ? (title: recipe.name, detail: '')
        : food != null && food.brand.isNotEmpty
        ? (title: food.name, detail: food.brand)
        : splitFoodName(food?.label ?? widget.fallbackName ?? '');
    void setPortion((String, double)? p, double n) {
      portion = p;
      count = n;
      if (p != null) c.text = _g(p.$2 * n);
    }

    String cs(double n) =>
        n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    final p = portion;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(ctx).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            names.title,
            style: tt.titleLarge,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (names.detail.isNotEmpty)
            Text(
              names.detail,
              style: tt.bodyMedium?.copyWith(color: C.dust),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (isServings || p != null)
                IconButton.filledTonal(
                  tooltip: 'Less',
                  onPressed: () => set(() {
                    if (p != null) {
                      setPortion(p, count > 1 ? count - 1 : 0.5);
                    } else {
                      c.text = _g(math.max(0.5, amount - 0.5));
                    }
                  }),
                  icon: const Icon(Icons.remove),
                ),
              if (isServings || p != null) const SizedBox(width: 8),
              if (p != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(cs(count), style: numeral(30)),
                )
              else
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: c,
                    autofocus: !isServings, // also when you tap "Enter g"
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    style: numeral(26),
                    decoration: InputDecoration(
                      suffixText: isServings ? 'serv.' : unit,
                    ),
                    onChanged: (_) => set(() {}),
                  ),
                ),
              if (isServings || p != null) const SizedBox(width: 8),
              if (isServings || p != null)
                IconButton.filledTonal(
                  tooltip: 'More',
                  onPressed: () => set(() {
                    if (p != null) {
                      setPortion(p, count < 1 ? 1 : count + 1);
                    } else {
                      c.text = _g(amount + 0.5);
                    }
                  }),
                  icon: const Icon(Icons.add),
                ),
              if (p != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '× ${p.$1}\n${_g(amount)} $unit',
                    style: tt.bodyMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ] else
                const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_n(macros.kcal), style: numeral(30)),
                  Text('kcal', style: tt.labelSmall),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Protein ${_g(macros.protein)} g   Carbs ${_g(macros.carbs)} g   Fat ${_g(macros.fat)} g',
            style: tt.bodyMedium?.copyWith(color: C.dust),
          ),
          if (!isServings) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final q in portions)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: p != null && p.$1 == q.$1 && p.$2 == q.$2,
                        showCheckmark: false,
                        label: Text(
                          '${q.$1.length > 28 ? '${q.$1.substring(0, 27)}…' : q.$1} (${_g(q.$2)} $unit)',
                        ),
                        onSelected: (_) => set(() => setPortion(q, 1)),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: p == null,
                      showCheckmark: false,
                      avatar: const Icon(Icons.edit, size: 16),
                      label: Text('Enter $unit'),
                      onSelected: (_) => set(() => portion = null),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (recipe != null) ...[
            const SizedBox(height: 6),
            Text(
              'Recipe makes ${_g(recipe.servings)} serving${recipe.servings == 1 ? '' : 's'}',
              style: tt.labelSmall,
            ),
          ],
          if (widget.showMeal) ...[
            const SizedBox(height: 14),
            _MealPicker(meal: m, onChanged: (v) => set(() => m = v)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.editing)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, (
                    amount: 0.0,
                    meal: m,
                    delete: true,
                    portion: null,
                    portionAmount: null,
                  )),
                  style: TextButton.styleFrom(foregroundColor: C.red),
                  child: const Text('Delete'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: amount <= 0
                    ? null
                    : () => Navigator.pop(ctx, (
                        amount: amount,
                        meal: m,
                        delete: false,
                        portion: p?.$1,
                        portionAmount: p?.$2,
                      )),
                child: Text(
                  widget.action ??
                      (widget.editing ? 'Save' : 'Add to ${meals[m]}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Energy input that accepts kJ (Australian labels) or kcal.
class _EnergyField extends StatelessWidget {
  final TextEditingController c;
  final bool kj;
  final ValueChanged<bool> onUnit;
  final String label;
  final VoidCallback? onChanged;
  const _EnergyField({
    required this.c,
    required this.kj,
    required this.onUnit,
    required this.label,
    this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => onChanged?.call(),
        ),
      ),
      const SizedBox(width: 8),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: const [
          ButtonSegment(value: false, label: Text('kcal')),
          ButtonSegment(value: true, label: Text('kJ')),
        ],
        selected: {kj},
        onSelectionChanged: (s) => onUnit(s.first),
      ),
    ],
  );
}

Widget _macroField(
  TextEditingController c,
  String label, {
  VoidCallback? onChanged,
}) => TextField(
  controller: c,
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
  decoration: InputDecoration(labelText: label, suffixText: 'g'),
  onChanged: onChanged == null ? null : (_) => onChanged(),
);

typedef QuickAddResult = ({String name, Macros macros, int meal, bool delete});

Future<QuickAddResult?> showQuickAddSheet(
  BuildContext context, {
  required int meal,
  FoodEntry? entry,
}) {
  final name = TextEditingController(
    text: entry?.name == 'Quick add' ? '' : entry?.name ?? '',
  );
  final e = TextEditingController(
    text: entry == null ? '' : _n(entry.macros.kcal),
  );
  final p = TextEditingController(
    text: entry == null || entry.macros.protein == 0
        ? ''
        : _g(entry.macros.protein),
  );
  final c = TextEditingController(
    text: entry == null || entry.macros.carbs == 0
        ? ''
        : _g(entry.macros.carbs),
  );
  final f = TextEditingController(
    text: entry == null || entry.macros.fat == 0 ? '' : _g(entry.macros.fat),
  );
  var kj = false;
  var m = entry?.meal ?? meal;
  return showModalBottomSheet<QuickAddResult>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final tt = Theme.of(ctx).textTheme;
        final energy = _num(e.text);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quick add', style: tt.titleLarge),
                Text(
                  'Just the numbers, for meals out or anything without a label.',
                  style: tt.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'What was it? (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                _EnergyField(
                  c: e,
                  kj: kj,
                  label: 'Energy',
                  onUnit: (v) => set(() => kj = v),
                  onChanged: () => set(() {}),
                ),
                if (kj && energy != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      '= ${_n(energy / 4.184)} kcal',
                      style: tt.labelSmall,
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _macroField(p, 'Protein')),
                    const SizedBox(width: 8),
                    Expanded(child: _macroField(c, 'Carbs')),
                    const SizedBox(width: 8),
                    Expanded(child: _macroField(f, 'Fat')),
                  ],
                ),
                const SizedBox(height: 14),
                _MealPicker(meal: m, onChanged: (v) => set(() => m = v)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (entry != null)
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, (
                          name: '',
                          macros: Macros.zero,
                          meal: m,
                          delete: true,
                        )),
                        style: TextButton.styleFrom(foregroundColor: C.red),
                        child: const Text('Delete'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: energy == null || energy <= 0
                          ? null
                          : () => Navigator.pop(ctx, (
                              name: name.text.trim(),
                              macros: Macros(
                                kj ? energy / 4.184 : energy,
                                _num(p.text) ?? 0,
                                _num(c.text) ?? 0,
                                _num(f.text) ?? 0,
                              ),
                              meal: m,
                              delete: false,
                            )),
                      child: Text(
                        entry == null ? 'Add to ${meals[m]}' : 'Save',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Create a food from its nutrition label (per 100 g).
Future<Food?> showCustomFoodSheet(
  BuildContext context, {
  String? barcode,
  String name = '',
}) {
  final n = TextEditingController(text: name);
  final b = TextEditingController();
  final e = TextEditingController();
  final p = TextEditingController();
  final c = TextEditingController();
  final f = TextEditingController();
  final s = TextEditingController();
  var kj = true; // Australian labels lead with kJ
  return showModalBottomSheet<Food>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final tt = Theme.of(ctx).textTheme;
        final energy = _num(e.text);
        final ok = n.text.trim().isNotEmpty && energy != null;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create food', style: tt.titleLarge),
                Text(
                  'Copy the "per 100 g" column from the nutrition label.',
                  style: tt.bodySmall,
                ),
                if (barcode != null)
                  Text('Barcode $barcode', style: tt.labelSmall),
                const SizedBox(height: 14),
                TextField(
                  controller: n,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Name'),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: b,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Brand (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                _EnergyField(
                  c: e,
                  kj: kj,
                  label: 'Energy per 100 g',
                  onUnit: (v) => set(() => kj = v),
                  onChanged: () => set(() {}),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _macroField(p, 'Protein')),
                    const SizedBox(width: 8),
                    Expanded(child: _macroField(c, 'Carbs')),
                    const SizedBox(width: 8),
                    Expanded(child: _macroField(f, 'Fat')),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 180,
                  child: TextField(
                    controller: s,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Serving size (optional)',
                      suffixText: 'g',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: !ok
                        ? null
                        : () => Navigator.pop(
                            ctx,
                            Food(
                              id: barcode != null
                                  ? 'off:$barcode'
                                  : 'custom:${FoodStore.newId()}',
                              name: n.text.trim(),
                              brand: b.text.trim(),
                              barcode: barcode,
                              per100: Macros(
                                kj ? energy / 4.184 : energy,
                                _num(p.text) ?? 0,
                                _num(c.text) ?? 0,
                                _num(f.text) ?? 0,
                              ),
                              servingG: _num(s.text),
                            ),
                          ),
                    child: const Text('Save food'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showTargetsSheet(BuildContext context, AppStore store) {
  final food = store.food;
  final t = food.targets;
  final k = TextEditingController(text: _n(t.kcal));
  final p = TextEditingController(text: _n(t.protein));
  final c = TextEditingController(text: _n(t.carbs));
  final f = TextEditingController(text: _n(t.fat));
  final x = TextEditingController(
    text: t.trainingExtra == 0 ? '' : _n(t.trainingExtra),
  );
  final series = store.weightSeries;
  final kg = series.isEmpty ? null : series.last.value;
  final maint = food.maintenance(store.weights);
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final tt = Theme.of(ctx).textTheme;
        final kcal = _num(k.text) ?? 0;
        final pg = _num(p.text) ?? 0,
            cg = _num(c.text) ?? 0,
            fg = _num(f.text) ?? 0;
        final fromMacros = pg * 4 + cg * 4 + fg * 9;
        final hints = <String>[
          if (maint != null)
            'You maintain at about ${_n(maint.toDouble())} kcal. For fat loss, about 300–500 below that is a common start.',
          if (maint == null && kg != null)
            'Rough start: about ${_n(kg * 30)} kcal a day maintains ${fmtKg(kg)} kg for an active person. Gymmy will refine this from your logs.',
          if (kg != null)
            'Protein: about ${_n(kg * 1.6)}–${_n(kg * 2.2)} g a day (1.6–2.2 g per kg) supports muscle while lifting.',
        ];
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily targets', style: tt.titleLarge),
                for (final h in hints)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(h, style: tt.bodySmall),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: k,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Calories',
                    suffixText: 'kcal',
                  ),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _macroField(
                        p,
                        'Protein',
                        onChanged: () => set(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroField(
                        c,
                        'Carbs',
                        onChanged: () => set(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroField(f, 'Fat', onChanged: () => set(() {})),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Macros add up to ${_n(fromMacros)} kcal',
                        style: tt.labelSmall?.copyWith(
                          color: (fromMacros - kcal).abs() > 100
                              ? C.yellow
                              : C.dust,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => set(
                        () => c.text = _n(
                          math.max(
                            0,
                            ((_num(k.text) ?? 0) -
                                    (_num(p.text) ?? 0) * 4 -
                                    (_num(f.text) ?? 0) * 9) /
                                4,
                          ),
                        ),
                      ),
                      child: const Text('Fill carbs from the rest'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: x,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Extra on training days (optional)',
                    suffixText: 'kcal',
                    helperText:
                        'Added on days you do a program or free-log workout',
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: kcal <= 0
                        ? null
                        : () {
                            food.setTargets(
                              FoodTargets(
                                kcal: _num(k.text) ?? kcal,
                                protein: _num(p.text) ?? 0,
                                carbs: _num(c.text) ?? 0,
                                fat: _num(f.text) ?? 0,
                                trainingExtra: _num(x.text) ?? 0,
                              ),
                            );
                            Navigator.pop(ctx);
                          },
                    child: const Text('Save targets'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Recipes
// ---------------------------------------------------------------------------

class RecipesPage extends StatelessWidget {
  final AppStore store;
  const RecipesPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final food = store.food;
    return ListenableBuilder(
      listenable: food,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Recipes')),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RecipeEditor(store: store)),
          ),
          icon: const Icon(Icons.add),
          label: const Text('New recipe'),
        ),
        body: SideSafe(
          child: food.recipes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Make a recipe from its ingredients and their weights, then log it by the serving.',
                      style: tt.bodyMedium?.copyWith(color: C.dust),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                  children: [
                    for (final r in food.recipes)
                      _FoodTile(
                        title: r.name,
                        detail:
                            'Makes ${_g(r.servings)} serving${r.servings == 1 ? '' : 's'}, ${r.ingredients.length} ingredients',
                        meta:
                            'Per serving · ${_g(r.perServing.protein)} g protein',
                        kcal: _n(r.perServing.kcal),
                        icon: Icons.menu_book_outlined,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RecipeEditor(store: store, recipe: r),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Build a recipe from ingredients by weight; shows the whole recipe and per serving.
class RecipeEditor extends StatefulWidget {
  final AppStore store;
  final Recipe? recipe;
  const RecipeEditor({super.key, required this.store, this.recipe});
  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  late final Recipe _r = widget.recipe == null
      ? Recipe(id: FoodStore.newId(), name: '', servings: 4)
      : Recipe.fromJson(widget.recipe!.toJson()); // edit a copy until saved
  late final _name = TextEditingController(text: _r.name);
  late final _servings = TextEditingController(text: _g(_r.servings));
  final List<TextEditingController> _grams = [];

  @override
  void initState() {
    super.initState();
    for (final i in _r.ingredients) {
      _grams.add(TextEditingController(text: _g(i.grams)));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    for (final c in _grams) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addIngredient() async {
    final ing = await Navigator.push<Ingredient>(
      context,
      MaterialPageRoute(
        builder: (_) => AddFoodPage(
          store: widget.store,
          day: dayKey(DateTime.now()),
          meal: 0,
          pickOnly: true,
        ),
      ),
    );
    if (ing == null) return;
    setState(() {
      _r.ingredients.add(ing);
      _grams.add(TextEditingController(text: _g(ing.grams)));
    });
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _r.ingredients.isNotEmpty &&
      (_num(_servings.text) ?? 0) > 0;

  void _save() {
    _r
      ..name = _name.text.trim()
      ..servings = _num(_servings.text) ?? 1;
    widget.store.food.saveRecipe(_r);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final servings = _num(_servings.text) ?? 0;
    _r.servings = servings > 0 ? servings : 1;
    final total = _r.total;
    final per = _r.perServing;
    Widget macroRow(String label, Macros m, {String? extra}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: tt.labelMedium?.copyWith(color: C.dust)),
          ),
          Text(_n(m.kcal), style: numeral(24)),
          Text(' kcal', style: tt.labelSmall),
          const Spacer(),
          Text(
            'P ${_g(m.protein)}  C ${_g(m.carbs)}  F ${_g(m.fat)}${extra ?? ''}',
            style: tt.labelMedium,
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? 'New recipe' : 'Edit recipe'),
        actions: [
          if (widget.recipe != null)
            IconButton(
              tooltip: 'Delete recipe',
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete recipe?'),
                    content: const Text(
                      'Meals you already logged keep their calories.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  widget.store.food.deleteRecipe(widget.recipe!);
                  Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          TextButton(
            onPressed: _valid ? _save : null,
            child: const Text('Save'),
          ),
        ],
      ),
      body: SideSafe(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Recipe name',
                hintText: 'Chicken burrito bowls',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Makes', style: tt.bodyMedium),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  onPressed: () => setState(
                    () => _servings.text = _g(math.max(1, servings - 1)),
                  ),
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 70,
                  child: TextField(
                    controller: _servings,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: numeral(22),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () =>
                      setState(() => _servings.text = _g(servings + 1)),
                  icon: const Icon(Icons.add),
                ),
                const SizedBox(width: 10),
                Text('servings', style: tt.bodyMedium),
              ],
            ),
            SectionTitle(
              'Ingredients',
              trailing: Text(
                '${_g(_r.totalGrams)} g total',
                style: tt.labelSmall,
              ),
            ),
            for (var i = 0; i < _r.ingredients.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _r.ingredients[i].food.label,
                            style: tt.bodyMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${_n(_r.ingredients[i].macros.kcal)} kcal, ${_g(_r.ingredients[i].macros.protein)} g protein',
                            style: tt.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 86,
                      child: TextField(
                        controller: _grams[i],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        decoration: InputDecoration(
                          suffixText: _r.ingredients[i].food.unit,
                        ),
                        onChanged: (v) => setState(
                          () => _r.ingredients[i].grams = _num(v) ?? 0,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      onPressed: () => setState(() {
                        _r.ingredients.removeAt(i);
                        _grams.removeAt(i).dispose();
                      }),
                      icon: const Icon(Icons.close, size: 20, color: C.dust),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _addIngredient,
                icon: const Icon(Icons.add),
                label: const Text('Add ingredient'),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: C.mat,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Column(
                children: [
                  macroRow('Whole recipe', total),
                  const Divider(height: 18, color: C.steel),
                  macroRow(
                    'Per serving',
                    per,
                    extra: _r.totalGrams > 0
                        ? '\n${_g(_r.totalGrams / _r.servings)} g raw weight'
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
