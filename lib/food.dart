import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Nutrition per 100 g (or a whole recipe / one serving, depending on use).
class Macros {
  final double kcal, protein, carbs, fat;
  const Macros(this.kcal, this.protein, this.carbs, this.fat);
  static const zero = Macros(0, 0, 0, 0);
  Macros operator +(Macros o) =>
      Macros(kcal + o.kcal, protein + o.protein, carbs + o.carbs, fat + o.fat);
  Macros operator *(double k) =>
      Macros(kcal * k, protein * k, carbs * k, fat * k);
  List toJson() => [_r(kcal), _r(protein), _r(carbs), _r(fat)];
  factory Macros.fromJson(List j) => Macros(
    (j[0] as num).toDouble(),
    (j[1] as num).toDouble(),
    (j[2] as num).toDouble(),
    (j[3] as num).toDouble(),
  );
  static double _r(double v) => (v * 10).roundToDouble() / 10;
}

/// A food with nutrition per 100 g. [servingG] is the label's serving size, if known.
class Food {
  final String id; // "off:<barcode>", "gen:<slug>", "custom:<time>"
  final String name;
  final String brand;
  final String? barcode;
  final Macros per100;
  final double? servingG;
  final bool ml; // a drink measured in ml (nutrition per 100 mL)
  final List<(String, double)>
  portions; // e.g. ("1 banana, medium", 127.4) in g or ml
  const Food({
    this.portions = const [],
    required this.id,
    required this.name,
    this.brand = '',
    this.barcode,
    required this.per100,
    this.servingG,
    this.ml = false,
  });

  String get label => brand.isEmpty ? name : '$name, $brand';
  String get unit => ml ? 'ml' : 'g';
  bool get isGeneric =>
      id.startsWith('gen:') || id.startsWith('afcd:') || id.startsWith('au:');

  /// The usual amount: a medium or regular portion, else the label serving, else the first portion.
  double? get usualAmount {
    for (final p in portions) {
      if (RegExp(r'\b(medium|regular)\b').hasMatch(p.$1)) return p.$2;
    }
    if (servingG != null) return servingG;
    // Skip tiny bits (a segment, a bite-size piece) unless that's all there is.
    final real = portions
        .where(
          (p) => !RegExp(r'segment|bite-size|teaspoon|crumb').hasMatch(p.$1),
        )
        .toList();
    return real.isNotEmpty
        ? real.first.$2
        : (portions.isEmpty ? null : portions.first.$2);
  }

  Macros forGrams(double g) => per100 * (g / 100);

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    if (brand.isNotEmpty) 'b': brand,
    if (barcode != null) 'bc': barcode,
    'm': per100.toJson(),
    if (servingG != null) 's': servingG,
    if (ml) 'ml': true,
    if (portions.isNotEmpty)
      'pt': [
        for (final p in portions) [p.$1, p.$2],
      ],
  };
  factory Food.fromJson(Map<String, dynamic> j) => Food(
    id: j['id'] as String,
    name: j['n'] as String,
    brand: j['b'] as String? ?? '',
    barcode: j['bc'] as String?,
    per100: Macros.fromJson(j['m'] as List),
    servingG: (j['s'] as num?)?.toDouble(),
    ml: j['ml'] == true,
    portions: [
      for (final p in (j['pt'] as List? ?? const []))
        ((p as List)[0] as String, (p[1] as num).toDouble()),
    ],
  );
}

class Ingredient {
  final Food food;
  double grams;
  Ingredient(this.food, this.grams);
  Macros get macros => food.forGrams(grams);
  Map<String, dynamic> toJson() => {'f': food.toJson(), 'g': grams};
  factory Ingredient.fromJson(Map<String, dynamic> j) => Ingredient(
    Food.fromJson(j['f'] as Map<String, dynamic>),
    (j['g'] as num).toDouble(),
  );
}

/// A recipe made of ingredients by weight, split into [servings] portions.
class Recipe {
  final String id;
  String name;
  double servings;
  List<Ingredient> ingredients;
  Recipe({
    required this.id,
    required this.name,
    this.servings = 1,
    List<Ingredient>? ingredients,
  }) : ingredients = ingredients ?? [];

  Macros get total => ingredients.fold(Macros.zero, (a, i) => a + i.macros);
  Macros get perServing => total * (1 / (servings <= 0 ? 1 : servings));
  double get totalGrams => ingredients.fold(0.0, (a, i) => a + i.grams);

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    'sv': servings,
    'i': ingredients.map((i) => i.toJson()).toList(),
  };
  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
    id: j['id'] as String,
    name: j['n'] as String,
    servings: (j['sv'] as num).toDouble(),
    ingredients: (j['i'] as List)
        .map((e) => Ingredient.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

const meals = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];

/// One thing eaten. Totals are stored so later edits to a food or recipe don't change history.
class FoodEntry {
  final String id;
  int meal;
  String name;
  String? ref; // food id or "recipe:<id>"; null for quick add
  double amount; // grams, or servings when [servings] is true
  bool servings;
  String unit; // 'g' or 'ml' when not servings
  String? portion; // e.g. "mandarin, small" when logged as a number of portions
  double? portionAmount; // grams (or ml) in one portion
  Macros macros;
  FoodEntry({
    this.unit = 'g',
    this.portion,
    this.portionAmount,
    required this.id,
    required this.meal,
    required this.name,
    this.ref,
    required this.amount,
    this.servings = false,
    required this.macros,
  });

  String get amountLabel {
    if (ref == null) return 'Quick add';
    final a = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(1);
    if (servings) return '$a serving${amount == 1 ? '' : 's'}';
    final pa = portionAmount;
    if (portion != null && pa != null && pa > 0) {
      final n = amount / pa;
      final count = (n * 2).round() / 2; // halves
      final cs = count == count.roundToDouble()
          ? count.toStringAsFixed(0)
          : count.toStringAsFixed(1);
      return '$cs × $portion ($a $unit)';
    }
    return '$a $unit';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'ml': meal,
    'n': name,
    if (ref != null) 'r': ref,
    'a': amount,
    if (servings) 'sv': true,
    if (unit != 'g') 'u': unit,
    if (portion != null) 'pl': portion,
    if (portionAmount != null) 'pa': portionAmount,
    'm': macros.toJson(),
  };
  factory FoodEntry.fromJson(Map<String, dynamic> j) => FoodEntry(
    id: j['id'] as String,
    meal: j['ml'] as int,
    name: j['n'] as String,
    ref: j['r'] as String?,
    amount: (j['a'] as num).toDouble(),
    servings: j['sv'] == true,
    unit: j['u'] as String? ?? 'g',
    portion: j['pl'] as String?,
    portionAmount: (j['pa'] as num?)?.toDouble(),
    macros: Macros.fromJson(j['m'] as List),
  );
}

class FoodTargets {
  double kcal, protein, carbs, fat;
  double trainingExtra; // extra kcal on training days
  FoodTargets({
    this.kcal = 2200,
    this.protein = 150,
    this.carbs = 220,
    this.fat = 70,
    this.trainingExtra = 0,
  });
  Map<String, dynamic> toJson() => {
    'k': kcal,
    'p': protein,
    'c': carbs,
    'f': fat,
    't': trainingExtra,
  };
  factory FoodTargets.fromJson(Map<String, dynamic> j) => FoodTargets(
    kcal: (j['k'] as num).toDouble(),
    protein: (j['p'] as num).toDouble(),
    carbs: (j['c'] as num).toDouble(),
    fat: (j['f'] as num).toDouble(),
    trainingExtra: (j['t'] as num? ?? 0).toDouble(),
  );
}

/// Food log, saved foods, recipes and targets. Stored in shared preferences
/// (keys `foodLog`, `foods`, `recipes`, `foodTargets`, `foodSetUp`) so backups include them.
class FoodStore extends ChangeNotifier {
  SharedPreferences? _p;
  Map<String, List<FoodEntry>> log = {}; // day key -> entries
  List<Food> saved = []; // foods you've used or created, most recent first
  List<Recipe> recipes = [];
  FoodTargets targets = FoodTargets();
  bool targetsSet = false;

  static const keys = [
    'foodLog',
    'foods',
    'recipes',
    'foodTargets',
    'foodSetUp',
  ];

  Future<void> load(SharedPreferences p) async {
    _p = p;
    read();
    await loadAfcd();
  }

  void read() {
    final p = _p;
    if (p == null) return;
    log = {};
    final l = p.getString('foodLog');
    if (l != null) {
      log = (jsonDecode(l) as Map<String, dynamic>).map(
        (k, v) => MapEntry(
          k,
          (v as List)
              .map((e) => FoodEntry.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
    }
    final f = p.getString('foods');
    saved = f == null
        ? []
        : (jsonDecode(f) as List)
              .map((e) => Food.fromJson(e as Map<String, dynamic>))
              .toList();
    final r = p.getString('recipes');
    recipes = r == null
        ? []
        : (jsonDecode(r) as List)
              .map((e) => Recipe.fromJson(e as Map<String, dynamic>))
              .toList();
    final t = p.getString('foodTargets');
    targets = t == null
        ? FoodTargets()
        : FoodTargets.fromJson(jsonDecode(t) as Map<String, dynamic>);
    targetsSet = p.getBool('foodSetUp') ?? false;
    notifyListeners();
  }

  void _saveLog() {
    log.removeWhere((k, v) => v.isEmpty);
    _p?.setString(
      'foodLog',
      jsonEncode(
        log.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
      ),
    );
  }

  void _saveFoods() =>
      _p?.setString('foods', jsonEncode(saved.map((f) => f.toJson()).toList()));
  void _saveRecipes() => _p?.setString(
    'recipes',
    jsonEncode(recipes.map((r) => r.toJson()).toList()),
  );

  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  // ---------- Log ----------
  List<FoodEntry> entriesFor(String day) => log[day] ?? const [];
  Macros totalFor(String day) =>
      entriesFor(day).fold(Macros.zero, (a, e) => a + e.macros);

  void addEntry(String day, FoodEntry e) {
    log.putIfAbsent(day, () => []).add(e);
    _saveLog();
    notifyListeners();
  }

  void updateEntry() {
    _saveLog();
    notifyListeners();
  }

  void removeEntry(String day, FoodEntry e) {
    log[day]?.remove(e);
    _saveLog();
    notifyListeners();
  }

  /// Log [grams] of [food] and keep it in your saved foods (moved to the front).
  void logFood(
    String day,
    int meal,
    Food food,
    double grams, {
    String? portion,
    double? portionAmount,
  }) {
    remember(food);
    addEntry(
      day,
      FoodEntry(
        id: newId(),
        meal: meal,
        name: food.label,
        ref: food.id,
        amount: grams,
        unit: food.unit,
        portion: portion,
        portionAmount: portion == null ? null : portionAmount,
        macros: food.forGrams(grams),
      ),
    );
  }

  void logRecipe(String day, int meal, Recipe r, double servings) {
    addEntry(
      day,
      FoodEntry(
        id: newId(),
        meal: meal,
        name: r.name,
        ref: 'recipe:${r.id}',
        amount: servings,
        servings: true,
        macros: r.perServing * servings,
      ),
    );
  }

  void quickAdd(String day, int meal, String name, Macros m) => addEntry(
    day,
    FoodEntry(
      id: newId(),
      meal: meal,
      name: name.trim().isEmpty ? 'Quick add' : name.trim(),
      amount: 0,
      macros: m,
    ),
  );

  // ---------- Saved foods ----------
  void remember(Food f) {
    saved.removeWhere((x) => x.id == f.id);
    saved.insert(0, f);
    if (saved.length > 300) saved.removeRange(300, saved.length);
    _saveFoods();
  }

  void forget(Food f) {
    saved.removeWhere((x) => x.id == f.id);
    _saveFoods();
    notifyListeners();
  }

  Food? foodById(String id) {
    for (final f in saved) {
      if (f.id == id) return f;
    }
    if (id.startsWith('afcd:') || id.startsWith('au:')) {
      for (final f in afcdFoods) {
        if (f.id == id) return f;
      }
    }
    for (final f in genericFoods) {
      if (f.id == id) return f;
    }
    return null;
  }

  Recipe? recipeById(String id) {
    for (final r in recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// The amount last logged for a food or recipe (grams or servings).
  double? lastAmount(String ref) {
    final days = log.keys.toList()..sort();
    for (final d in days.reversed) {
      for (final e in log[d]!.reversed) {
        if (e.ref == ref) return e.amount;
      }
    }
    return null;
  }

  /// Most-used foods and recipes lately, for one-tap chips.
  List<String> frequentRefs({int max = 6}) {
    final counts = <String, double>{};
    final days = log.keys.toList()..sort();
    final recent = days.length > 30 ? days.sublist(days.length - 30) : days;
    for (var i = 0; i < recent.length; i++) {
      for (final e in log[recent[i]]!) {
        if (e.ref == null) continue;
        counts[e.ref!] =
            (counts[e.ref!] ?? 0) + 1 + i / recent.length; // favour recent days
      }
    }
    final refs =
        counts.keys
            .where(
              (r) => r.startsWith('recipe:')
                  ? recipeById(r.substring(7)) != null
                  : foodById(r) != null,
            )
            .toList()
          ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return refs.take(max).toList();
  }

  // ---------- Recipes ----------
  void saveRecipe(Recipe r) {
    final i = recipes.indexWhere((x) => x.id == r.id);
    if (i < 0) {
      recipes.insert(0, r);
    } else {
      recipes[i] = r;
    }
    _saveRecipes();
    notifyListeners();
  }

  void deleteRecipe(Recipe r) {
    recipes.removeWhere((x) => x.id == r.id);
    _saveRecipes();
    notifyListeners();
  }

  // ---------- Targets ----------
  void setTargets(FoodTargets t) {
    targets = t;
    targetsSet = true;
    _p?.setString('foodTargets', jsonEncode(t.toJson()));
    _p?.setBool('foodSetUp', true);
    notifyListeners();
  }

  /// Estimated maintenance calories from what you ate and how your weight moved
  /// over the last 3 weeks. Needs at least 10 logged days and 6 weigh-ins over 10+ days.
  int? maintenance(Map<String, double> weights, {DateTime? today}) {
    final now = today ?? DateTime.now();
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 21));
    final eaten = <double>[];
    for (var i = 1; i <= 21; i++) {
      final d = start.add(Duration(days: i - 1));
      final k = _key(d);
      final t = totalFor(k).kcal;
      if (t > 300) eaten.add(t); // ignore days barely logged
    }
    final pts = <(double, double)>[];
    weights.forEach((k, v) {
      final d = DateTime.tryParse(k);
      if (d == null || d.isBefore(start) || d.isAfter(now)) return;
      pts.add((d.difference(start).inDays.toDouble(), v));
    });
    if (eaten.length < 10 || pts.length < 6) return null;
    final xs = pts.map((p) => p.$1);
    if (xs.reduce(math.max) - xs.reduce(math.min) < 10) return null;
    // least-squares slope, kg per day
    final n = pts.length;
    final mx = pts.fold(0.0, (a, p) => a + p.$1) / n;
    final my = pts.fold(0.0, (a, p) => a + p.$2) / n;
    var sxy = 0.0, sxx = 0.0;
    for (final p in pts) {
      sxy += (p.$1 - mx) * (p.$2 - my);
      sxx += (p.$1 - mx) * (p.$1 - mx);
    }
    final slope = sxx == 0 ? 0 : sxy / sxx;
    final avg = eaten.reduce((a, b) => a + b) / eaten.length;
    final tdee = avg - slope * 7700; // ~7700 kcal per kg of body weight
    return ((tdee / 50).round() * 50);
  }

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// ---------------------------------------------------------------------------
// Open Food Facts
// ---------------------------------------------------------------------------

class FoodLookupException implements Exception {
  final String message;
  FoodLookupException(this.message);
  @override
  String toString() => message;
}

/// Open Food Facts (free, open food database). Australian products are preferred.
///
/// Full-text search is rate limited by Open Food Facts (10 searches a minute per user), so
/// results are cached, the app only searches once you stop typing, and it tries the newer
/// Search-a-licious service before the legacy search.
class OpenFoodFacts {
  static http.Client client = http.Client();
  static const _headers = {
    'User-Agent': 'Gymmy/2.7 (https://github.com/t3nsaiii-ctrl/Gymmy)',
  };
  static const _fields =
      'code,product_name,product_name_en,brands,nutriments,serving_quantity,countries,countries_tags';
  static final Map<String, List<Food>> _cache = {};
  static final List<DateTime> _legacyCalls = [];
  static final List<DateTime> _productCalls = [];

  static bool _australian(Map p) {
    for (final k in ['countries', 'countries_tags']) {
      final v = p[k];
      if (v is List && v.contains('en:australia')) return true;
      if (v is String && v.toLowerCase().contains('australia')) return true;
    }
    return false;
  }

  /// Look up a barcode. Returns null if Open Food Facts doesn't know it or has no nutrition for it.
  static Future<Food?> barcode(String code) async {
    final uri = Uri.https(
      'world.openfoodfacts.org',
      '/api/v2/product/$code.json',
      {'fields': _fields},
    );
    final j = await _get(uri);
    if (j['status'] != 1 || j['product'] is! Map) return null;
    return parse(Map<String, dynamic>.from(j['product'] as Map), code: code);
  }

  /// Full-text search, Australian products first.
  static Future<List<Food>> search(String query) async {
    final q = query.trim().toLowerCase();
    final hit = _cache[q];
    if (hit != null) return hit;
    List<Food> out = [];
    Object? firstError;
    try {
      out = await _searchalicious(q);
    } catch (e) {
      firstError = e;
    }
    if (out.isEmpty) {
      try {
        out = await _legacy(q, 'au.openfoodfacts.org');
        if (out.isEmpty) out = await _legacy(q, 'world.openfoodfacts.org');
      } catch (e) {
        throw firstError is FoodLookupException && e is! FoodLookupException
            ? firstError
            : e;
      }
    }
    _cache[q] = out;
    return out;
  }

  static Future<List<Food>> _searchalicious(String q) async {
    final uri = Uri.https('search.openfoodfacts.org', '/search', {
      'q': q,
      'page_size': '40',
      'langs': 'en',
      'fields': _fields,
    });
    final j = await _get(uri, timeout: 10);
    final hits = j['hits'];
    if (hits is! List) return [];
    // Australian products first, then by relevance.
    final products = [
      for (final h in hits)
        if (h is Map) Map<String, dynamic>.from(h),
    ];
    final ordered = [
      ...products.where(_australian),
      ...products.where((p) => !_australian(p)),
    ];
    // Search often leaves out nutrition. Fill the top results in from their barcodes
    // (product lookups have a much higher limit than searches).
    final missing = <String>[];
    for (final p in ordered) {
      if (parse(p) == null && p['code'] != null && missing.length < 12)
        missing.add(p['code'].toString());
    }
    final filled = <String, Food>{};
    if (missing.isNotEmpty) {
      final now = DateTime.now();
      _productCalls.removeWhere((t) => now.difference(t).inSeconds >= 60);
      final allowed = missing
          .take((90 - _productCalls.length).clamp(0, 12))
          .toList();
      _productCalls.addAll(allowed.map((_) => now));
      final got = await Future.wait(
        allowed.map((c) => barcode(c).catchError((_) => null)),
      );
      for (var i = 0; i < allowed.length; i++) {
        final f = got[i];
        if (f != null) filled[allowed[i]] = f;
      }
    }
    final out = <Food>[];
    final seen = <String>{};
    for (final p in ordered) {
      final f = parse(p) ?? filled[p['code']?.toString()];
      if (f != null && seen.add(f.id)) out.add(f);
    }
    return out;
  }

  static Future<List<Food>> _legacy(String q, String host) async {
    final now = DateTime.now();
    _legacyCalls.removeWhere((t) => now.difference(t).inSeconds >= 60);
    if (_legacyCalls.length >= 8) {
      final wait = 60 - now.difference(_legacyCalls.first).inSeconds;
      throw FoodLookupException(
        'Open Food Facts allows about 10 searches a minute. Try again in ${wait}s, '
        'or scan the barcode instead (no limit).',
      );
    }
    _legacyCalls.add(now);
    final uri = Uri.https(host, '/cgi/search.pl', {
      'search_terms': q,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '30',
      'fields': _fields,
    });
    final j = await _get(uri, timeout: 20);
    final out = <Food>[];
    final seen = <String>{};
    for (final p in (j['products'] as List? ?? const [])) {
      if (p is! Map) continue;
      final f = parse(Map<String, dynamic>.from(p));
      if (f != null && seen.add(f.id)) out.add(f);
    }
    return out;
  }

  static Future<Map<String, dynamic>> _get(Uri uri, {int timeout = 15}) async {
    http.Response r;
    try {
      r = await client
          .get(uri, headers: _headers)
          .timeout(Duration(seconds: timeout));
    } on TimeoutException {
      throw FoodLookupException(
        'Open Food Facts is slow right now. Try again, or scan the barcode.',
      );
    } catch (_) {
      throw FoodLookupException(
        "Couldn't reach Open Food Facts. Check your internet connection.",
      );
    }
    if (r.statusCode == 404) return {};
    if (r.statusCode == 429) {
      throw FoodLookupException(
        'Open Food Facts allows about 10 searches a minute. Wait a minute and try again.',
      );
    }
    if (r.statusCode >= 500) {
      throw FoodLookupException(
        'Open Food Facts is busy (error ${r.statusCode}). Try again in a minute.',
      );
    }
    if (r.statusCode != 200)
      throw FoodLookupException(
        'Open Food Facts error ${r.statusCode}. Try again.',
      );
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map<String, dynamic> ? j : {};
    } catch (_) {
      // Sometimes an HTML "busy" page comes back instead of data.
      throw FoodLookupException(
        'Open Food Facts sent back something unexpected. Try again in a minute.',
      );
    }
  }

  /// Turn an Open Food Facts product into a [Food]; null without usable nutrition.
  @visibleForTesting
  static Food? parse(Map<String, dynamic> p, {String? code}) {
    final n = p['nutriments'];
    if (n is! Map) return null;
    double? num_(String k) {
      final v = n[k];
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    var kcal = num_('energy-kcal_100g');
    if (kcal == null) {
      final kj =
          num_('energy-kj_100g') ?? num_('energy_100g'); // energy_100g is in kJ
      if (kj != null) kcal = kj / 4.184;
    }
    if (kcal == null) return null;
    String text(Object? v) {
      if (v is String) return v.trim();
      if (v is Map)
        return text(
          v['en'] ?? v['main'] ?? (v.values.isEmpty ? null : v.values.first),
        );
      if (v is List && v.isNotEmpty) return text(v.first);
      return '';
    }

    final en = text(p['product_name_en']);
    final name = en.isNotEmpty ? en : text(p['product_name']);
    if (name.isEmpty) return null;
    final brandsRaw = p['brands'];
    // Brands can come as "Dare, Lion" or ["xx:Starbucks"]; keep the first, without a language prefix.
    final brand =
        (brandsRaw is List
                ? brandsRaw.join(', ')
                : (brandsRaw as String? ?? ''))
            .split(',')
            .first
            .trim()
            .replaceFirst(RegExp(r'^[a-z]{2}:'), '');
    final bc = (code ?? p['code']?.toString() ?? '').trim();
    final sq = p['serving_quantity'];
    final serving = sq is num
        ? sq.toDouble()
        : (sq is String ? double.tryParse(sq) : null);
    return Food(
      id: bc.isEmpty ? 'off:${name.hashCode}' : 'off:$bc',
      name: name,
      brand: brand,
      barcode: bc.isEmpty ? null : bc,
      per100: Macros(
        kcal,
        num_('proteins_100g') ?? 0,
        num_('carbohydrates_100g') ?? 0,
        num_('fat_100g') ?? 0,
      ),
      servingG: serving != null && serving > 0 ? serving : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Everyday whole foods (typical values per 100 g), for recipes and offline use.
// ---------------------------------------------------------------------------

Food _g(
  String name,
  double k,
  double p,
  double c,
  double f, [
  double? serving,
]) => Food(
  id: 'gen:${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
  name: name,
  per100: Macros(k, p, c, f),
  servingG: serving,
);

final genericFoods = <Food>[
  _g('Chicken breast, raw', 120, 22.5, 0, 2.6),
  _g('Chicken breast, cooked', 165, 31, 0, 3.6),
  _g('Chicken thigh, skinless, raw', 121, 19.7, 0, 4.1),
  _g('Beef mince, lean (5% fat), raw', 137, 21.4, 0, 5),
  _g('Beef mince, regular (15% fat), raw', 215, 18.6, 0, 15),
  _g('Salmon, raw', 208, 20, 0, 13),
  _g('Tuna in springwater, drained', 116, 25.5, 0, 0.8, 95),
  _g('Prawns, raw', 85, 20.1, 0, 0.5),
  _g('Tofu, firm', 144, 17.3, 2.8, 8.7),
  _g('Egg, whole', 143, 12.6, 0.7, 9.5, 50),
  _g('Egg white', 52, 10.9, 0.7, 0.2, 33),
  _g('White rice, cooked', 130, 2.7, 28.2, 0.3),
  _g('White rice, uncooked', 365, 7.1, 80, 0.7),
  _g('Brown rice, cooked', 123, 2.7, 25.6, 1),
  _g('Pasta, dry', 371, 13, 75, 1.5),
  _g('Pasta, cooked', 158, 5.8, 30.9, 0.9),
  _g('Rolled oats', 379, 13.2, 67.7, 6.5, 40),
  _g('White bread', 265, 9, 49, 3.2, 35),
  _g('Wholemeal bread', 247, 13, 41, 3.4, 35),
  _g('Potato, raw', 77, 2, 17.5, 0.1),
  _g('Sweet potato, raw', 86, 1.6, 20.1, 0.1),
  _g('Lentils, cooked', 116, 9, 20.1, 0.4),
  _g('Chickpeas, cooked', 164, 8.9, 27.4, 2.6),
  _g('Banana', 89, 1.1, 22.8, 0.3, 120),
  _g('Apple', 52, 0.3, 13.8, 0.2, 180),
  _g('Blueberries', 57, 0.7, 14.5, 0.3),
  _g('Avocado', 160, 2, 8.5, 14.7),
  _g('Broccoli', 34, 2.8, 6.6, 0.4),
  _g('Spinach', 23, 2.9, 3.6, 0.4),
  _g('Carrot', 41, 0.9, 9.6, 0.2),
  _g('Onion', 40, 1.1, 9.3, 0.1),
  _g('Tomato', 18, 0.9, 3.9, 0.2),
  _g('Milk, full cream', 61, 3.2, 4.8, 3.3, 250),
  _g('Milk, skim', 34, 3.4, 5, 0.1, 250),
  _g('Greek yoghurt, plain, no fat', 59, 10.2, 3.6, 0.4, 170),
  _g('Cottage cheese, reduced fat', 81, 10.5, 4.8, 2.3),
  _g('Cheddar cheese', 403, 24.9, 1.3, 33.1, 20),
  _g('Whey protein powder (typical)', 380, 78, 7, 6, 30),
  _g('Peanut butter', 588, 25, 20, 50, 20),
  _g('Almonds', 579, 21.2, 21.6, 49.9, 30),
  _g('Olive oil', 884, 0, 0, 100, 14),
  _g('Butter', 717, 0.9, 0.1, 81, 10),
  _g('Honey', 304, 0.3, 82.4, 0, 21),
  _g('Sugar', 387, 0, 100, 0),
];

// ---------------------------------------------------------------------------
// Australian foods from FSANZ (AUSNUT 2023 + Australian Food Composition Database Release 3),
// bundled for offline use. Built by tools/afcd/build_foods_au.py into assets/foods_au.json.
// ---------------------------------------------------------------------------

List<Food> afcdFoods = [];
const afcdCredit =
    'AUSNUT 2023 and the Australian Food Composition Database, Food Standards Australia New Zealand';

Future<void> loadAfcd() async {
  if (afcdFoods.isNotEmpty) return;
  try {
    final j = jsonDecode(
      await rootBundle.loadString('assets/foods_au.json'),
    ) as Map<String, dynamic>;
    afcdFoods = [
      for (final f in j['foods'] as List)
        Food(
          id: f[0] as String,
          name: f[1] as String,
          per100: Macros(
            (f[2] as num).toDouble(),
            (f[3] as num).toDouble(),
            (f[4] as num).toDouble(),
            (f[5] as num).toDouble(),
          ),
          ml: f[6] == 1,
          portions: [
            for (final p in f[7] as List)
              ((p as List)[0] as String, (p[1] as num).toDouble()),
          ],
        ),
    ];
  } catch (e) {
    debugPrint('Australian foods not loaded: $e');
  }
}

List<String> _words(String q) => q
    .toLowerCase()
    .split(RegExp(r'[\s,]+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// How well a food name matches the search words (higher is better); null if not every word matches.
double? matchScore(String name, List<String> words) {
  final n = name.toLowerCase();
  if (words.isEmpty) return 0;
  var score = 0.0;
  for (final w in words) {
    final i = n.indexOf(w);
    if (i < 0) return null;
    if (RegExp('(^|[^a-z])${RegExp.escape(w)}([^a-z]|\$)').hasMatch(n))
      score += 2; // whole word
    score += 1 - i / (n.length + 1); // earlier is better
  }
  if (n.startsWith(words.first)) score += 3;
  // "Banana, cavendish" beats "Banana split": the food's main name is exactly what you typed.
  final main = n.split(',').first.trim();
  if (words.contains(main) || main == words.join(' ')) score += 2;
  if (n.contains('not further defined'))
    score += 1; // FSANZ's generic, everyday version
  if (n.contains('raw')) score += 0.3;
  if (n.contains(', white')) score += 0.4; // white rice, white bread
  if (n.contains("cow's milk"))
    score += 0.8; // plain "latte" -> made with cow's milk
  // Push less likely versions down, unless you searched for them.
  for (final odd in _unlikely) {
    if (n.contains(odd) && !words.any(odd.contains)) score -= 1.5;
  }
  return score - n.length / 200; // prefer shorter, plainer names
}

const _unlikely = [
  'powder',
  'human',
  'infant',
  'yolk',
  'chip',
  'dried',
  'dehydrated',
  'concentrate',
  'canned',
  'skin & fat',
  'mix',
  'emu',
  'duck',
  'quail',
  'albumen',
  'goose',
  'duck egg',
  'scotch',
  'preserved',
  'home-brewed',
  'de-alcoholised',
  'split',
  'sweet',
  'baby',
  'toddler',
  'gluten free',
  'decaffeinated',
  'breadcrumb',
  'battered',
  'fried',
];

List<Food> _ranked(Iterable<Food> foods, List<String> words) {
  final scored = <(Food, double)>[];
  for (final f in foods) {
    final sc = matchScore(f.label, words);
    if (sc != null) scored.add((f, sc));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final x in scored) x.$1];
}

/// Your saved foods that match (in your order when not searching).
List<Food> savedMatches(FoodStore s, String q) {
  final w = _words(q);
  return w.isEmpty ? s.saved : _ranked(s.saved, w);
}

/// Australian foods that match, best first (none when not searching).
List<Food> afcdMatches(String q, {Set<String> skip = const {}}) {
  final w = _words(q);
  if (w.isEmpty) return const [];
  return _ranked(afcdFoods.where((f) => !skip.contains(f.id)), w);
}

/// Local matches: saved foods first, then Australian foods.
List<Food> localSearch(FoodStore s, String q) {
  final saved = savedMatches(s, q);
  return [...saved, ...afcdMatches(q, skip: saved.map((f) => f.id).toSet())];
}

/// "1 mandarin, small" -> "mandarin, small" (the count is shown separately).
String portionName(String label) => label.replaceFirst(RegExp(r'^1 '), '');

/// FSANZ names read "Food, type, preparation, ...". Splits one into a short name (the first two
/// parts) and the rest as detail: "Banana, cavendish, peeled, raw" -> ("Banana, cavendish", "Peeled, raw").
({String title, String detail}) splitFoodName(String name) {
  final parts = <String>[];
  var depth = 0, start = 0;
  for (var i = 0; i < name.length; i++) {
    final ch = name[i];
    if (ch == '(') depth++;
    if (ch == ')') depth = depth > 0 ? depth - 1 : 0;
    if (ch == ',' && depth == 0) {
      parts.add(name.substring(start, i).trim());
      start = i + 1;
    }
  }
  parts.add(name.substring(start).trim());
  parts.removeWhere((p) => p.isEmpty);
  String spaced(String t) =>
      t.replaceAllMapped(RegExp(r'(?<=[A-Za-z])/(?=[A-Za-z])'), (_) => ' / ');
  if (parts.length <= 2) return (title: spaced(parts.join(', ')), detail: '');
  final rest = parts.sublist(2).join(', ');
  return (
    title: spaced(parts.take(2).join(', ')),
    detail: rest[0].toUpperCase() + rest.substring(1),
  );
}
