import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ---------- Program definitions (loaded from assets/<program>.json) ----------

class ProgExercise {
  final String name, notes, wuSets, wuReps, sets, reps, rpe, tempo, rest;

  /// An exercise added as a superset partner: same sets and reps as [anchor], no notes.
  ProgExercise.partnerOf(ProgExercise anchor, this.name)
    : notes = '',
      wuSets = '',
      wuReps = '',
      sets = anchor.sets,
      reps = anchor.reps,
      rpe = '',
      tempo = '',
      rest = anchor.rest;

  ProgExercise.fromJson(Map<String, dynamic> j)
    : name = j['name'],
      notes = j['notes'],
      wuSets = j['wuSets'],
      wuReps = j['wuReps'],
      sets = j['sets'],
      reps = j['reps'],
      rpe = j['rpe'],
      tempo = j['tempo'],
      rest = j['rest'];

  /// Number of work-set rows to show (upper bound of a range, min 1).
  int get setCount {
    final nums = RegExp(r'\d+')
        .allMatches(sets)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    if (nums.isEmpty) return 1;
    return nums.last.clamp(1, 12);
  }

  /// Target reps for set [i] when the program lists them per set
  /// ("Set 1 - 10 reps Set 2 - 8 reps ..."), otherwise the overall reps text.
  String targetFor(int i) {
    final per = RegExp(r'Set\s*(\d+)\s*-\s*([^S]+?)(?=\s*Set\s*\d|$)')
        .allMatches(reps);
    for (final m in per) {
      if (int.parse(m.group(1)!) == i + 1) return m.group(2)!.trim();
    }
    return reps;
  }

  /// Short reps label: "15, 10, 8, 5 reps" when the program lists reps per set.
  String get repsLabel {
    if (!RegExp(r'Set\s*1\s*-').hasMatch(reps)) return reps;
    final t = [
      for (var i = 0; i < setCount; i++)
        targetFor(i).replaceAll(RegExp(r'\s*reps?'), ''),
    ];
    return '${t.join(', ')} reps';
  }

  /// Rest in seconds parsed from the program text, or null if none / "as needed".
  int? get restSeconds => parseRest(rest);
}

int? parseRest(String s) {
  final t = s.toLowerCase();
  final m = RegExp(r'(\d+)').firstMatch(t);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  if (t.contains('min') ||
      (t.contains('repeat') && !RegExp(r'\d+\s*s').hasMatch(t))) {
    return n * 60;
  }
  return n;
}

class ProgGroup {
  final String name, note;
  final List<ProgExercise> exercises;
  ProgGroup.fromJson(Map<String, dynamic> j)
    : name = j['name'],
      note = j['note'],
      exercises = (j['exercises'] as List)
          .map((e) => ProgExercise.fromJson(e as Map<String, dynamic>))
          .toList();
}

class ProgDay {
  final int week, day;
  final String name;
  final List<ProgGroup> groups;
  ProgDay.fromJson(Map<String, dynamic> j)
    : week = j['week'],
      day = j['day'],
      name = j['name'],
      groups = (j['groups'] as List)
          .map((g) => ProgGroup.fromJson(g as Map<String, dynamic>))
          .toList();
  String get key => '$week-$day';
}

/// Everything that differs between programs.
class ProgramMeta {
  final String id, title, asset, logsKey;
  final String blockName; // "Wave" or "Phase"
  final int weeksPerBlock;
  final Map<int, String> focus; // block number -> summary
  final Map<String, List<String>> keyLifts; // display name -> exercise names
  final List<(String, String)> guide; // extra how-to notes (title, text)
  final String summary;
  const ProgramMeta({
    required this.id,
    required this.title,
    required this.asset,
    required this.logsKey,
    required this.blockName,
    required this.weeksPerBlock,
    required this.focus,
    required this.keyLifts,
    required this.guide,
    required this.summary,
  });
}

const programs = [
  ProgramMeta(
    id: 'get_lean',
    title: 'Get Lean',
    asset: 'assets/get_lean.json',
    logsKey: 'getlean_logs',
    blockName: 'Wave',
    weeksPerBlock: 3,
    summary: '12 weeks, 5 workouts a week. Fat loss while building strength.',
    focus: {
      1:
          'Foundation: slow tempo on the big barbell lifts, lighter weights and lower volume. '
          'Learn the movements; each week builds to the hardest week 3.',
      2:
          'Pause squats and pause bench to build strength at the sticking point. '
          'Drop sets appear in accessories, and the met con is a descending-rep circuit (10 down to 1).',
      3:
          'Wave loading on the main lifts (heavier repeats of a rep pair, then a back-off set). '
          'Steady-state treadmill work plus a building-rep circuit.',
      4:
          'Power work: reps drop as weight climbs each set, with an optional new 1–3 rep max in week 12. '
          'Contrast sets (slow reps into fast reps) and a 1-mile run finisher.',
    },
    keyLifts: {
      'Squat': ['Barbell Squat', 'Barbell Pause Squat'],
      'Bench': ['Barbell Bench Press', 'Barbell Bench Press Pause on Chest'],
      'Deadlift': ['Barbell Deadlift'],
      'Overhead Press': [
        'Barbell Overhead Press',
        'Standing Barbell Overhead Press',
      ],
    },
    guide: [
      (
        'RPE',
        'How hard the set should feel out of 10. RPE 7 is a 7/10 effort with a few reps left.',
      ),
      (
        'Tempo',
        'How fast to move, usually the lowering part, e.g. "4s to bottom position".',
      ),
      (
        'Warm-up sets',
        'Lighter sets before your work sets. You do not need to log them.',
      ),
    ],
  ),
  ProgramMeta(
    id: 'ascension',
    title: 'Ascension',
    asset: 'assets/ascension.json',
    logsKey: 'ascension_logs',
    blockName: 'Phase',
    weeksPerBlock: 4,
    summary: '16 weeks in 4 phases, 4 sessions a week.',
    focus: {
      1:
          'Upper and lower split with A and B days. 3 sets of 10 on almost everything, '
          'with timed holds for core work.',
      2: 'New split: lower, push, pull and full body. Still 3 sets of 10, with arm and leg supersets.',
      3:
          'Lower, upper, back and all-round days, including a close-grip row drop set. '
          'Sets and reps aren\'t set in your plan yet: 3 sets are shown, so log the reps you do.',
      4:
          'Lower, upper, back and all-round days with new variations. '
          'Sets and reps aren\'t set in your plan yet: 3 sets are shown, so log the reps you do.',
    },
    keyLifts: {
      'Squat': ['Barbell Back Squat'],
      'Bench': ['Barbell Bench Press'],
      'Deadlift': ['Barbell Deadlift', 'Dumbbell Deadlift'],
      'Hip Thrust': ['Barbell Hip Thrust'],
    },
    guide: [
      (
        'Rest',
        'About 90 seconds between sets. No rest between exercises in a superset until you finish the whole superset.',
      ),
      ('Substitutions', 'Feel free to swap in an equivalent exercise.'),
      (
        'Weigh-ins',
        'Record your weight daily, ideally in the morning when you wake up.',
      ),
    ],
  ),
];

/// ---------- Logged progress ----------

class SetLog {
  double? kg;
  String reps;
  bool done;
  String type; // '' work set, 'w' warm-up, 'd' drop set, 'f' failure set
  SetLog({this.kg, this.reps = '', this.done = false, this.type = ''});
  List toJson() => [kg, reps, done, if (type.isNotEmpty) type];
  factory SetLog.fromJson(List j) => SetLog(
    kg: (j[0] as num?)?.toDouble(),
    reps: j[1] as String,
    done: j[2] as bool,
    type: j.length > 3 ? j[3] as String : '',
  );
}

/// Set types you can mark from the set number: label shown, badge letter, colour key.
const setTypes = <(String, String, String)>[
  ('', 'Work set', ''),
  ('w', 'Warm-up set', 'W'),
  ('d', 'Drop set', 'D'),
  ('f', 'Failure set', 'F'),
];

class DayLog {
  String? completed; // yyyy-MM-dd
  final Map<String, List<SetLog>> sets; // "group.exercise" -> sets
  String note;
  int? feel; // 1 (weak) .. 6 (strong)
  final Map<String, String>
  swaps; // "group.exercise" -> exercise done instead (this workout only)
  final Map<String, String>
  pairs; // "group.exercise" -> superset partner added (this workout only)
  int? started; // ms since epoch: first set ticked
  int? lastTick; // ms since epoch: most recent set ticked
  int? duration; // seconds, set when the workout is finished
  DayLog({
    this.completed,
    Map<String, List<SetLog>>? sets,
    this.note = '',
    this.feel,
    Map<String, String>? swaps,
    Map<String, String>? pairs,
    this.started,
    this.lastTick,
    this.duration,
  }) : sets = sets ?? {},
       swaps = swaps ?? {},
       pairs = pairs ?? {};
  Map<String, dynamic> toJson() => {
    'c': completed,
    's': sets.map((k, v) => MapEntry(k, v.map((s) => s.toJson()).toList())),
    if (note.isNotEmpty) 'n': note,
    if (feel != null) 'f': feel,
    if (swaps.isNotEmpty) 'w': swaps,
    if (pairs.isNotEmpty) 'p': pairs,
    if (started != null) 'st': started,
    if (lastTick != null) 'lt': lastTick,
    if (duration != null) 'du': duration,
  };
  factory DayLog.fromJson(Map<String, dynamic> j) => DayLog(
    completed: j['c'] as String?,
    sets: (j['s'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(
        k,
        (v as List).map((s) => SetLog.fromJson(s as List)).toList(),
      ),
    ),
    note: j['n'] as String? ?? '',
    feel: j['f'] as int?,
    swaps: (j['w'] as Map<String, dynamic>?)?.map(
      (k, v) => MapEntry(k, v as String),
    ),
    pairs: (j['p'] as Map<String, dynamic>?)?.map(
      (k, v) => MapEntry(k, v as String),
    ),
    started: j['st'] as int?,
    lastTick: j['lt'] as int?,
    duration: j['du'] as int?,
  );

  int get doneSets =>
      sets.values.fold(0, (n, l) => n + l.where((s) => s.done).length);
}

/// "Rest of program" swap: [from] is replaced by [to] for days with index >= [start]
/// (and < [end] when set, i.e. after it was undone from a later day).
class SwapRule {
  final String from, to;
  final int start;
  int? end;
  SwapRule(this.from, this.to, this.start, [this.end]);
  bool covers(int i) => i >= start && (end == null || i < end!);
  Map<String, dynamic> toJson() => {
    'from': from,
    'to': to,
    'start': start,
    if (end != null) 'end': end,
  };
  factory SwapRule.fromJson(Map<String, dynamic> j) => SwapRule(
    j['from'] as String,
    j['to'] as String,
    j['start'] as int,
    j['end'] as int?,
  );
}

/// Where an exercise's current name comes from.
enum SwapScope { workout, program }

class ProgramStore extends ChangeNotifier {
  final ProgramMeta meta;
  ProgramStore(this.meta);
  late List<List<ProgDay>> weeks;
  late SharedPreferences _p;
  Map<String, DayLog> logs = {};
  List<SwapRule> swapRules = [];
  String get _rulesKey => '${meta.logsKey}_swaps';

  /// "Rest of program" superset partners: [SwapRule.from] = exercise at the slot (as programmed),
  /// [SwapRule.to] = partner added after it.
  List<SwapRule> pairRules = [];
  String get _pairsKey => '${meta.logsKey}_pairs';

  /// Bumped when sets are filled programmatically so set rows rebuild their text fields.
  final Map<String, int> fillGen = {};

  /// Fields filled automatically from an earlier set this session ("k3"/"r3" per exercise key). Not saved.
  final Map<String, Set<String>> autoFilled = {};

  /// Ticked sets per day as of the last save, to spot new ticks for session timing.
  final Map<String, int> _doneCounts = {};

  Future<void> load() async {
    final raw = jsonDecode(await rootBundle.loadString(meta.asset));
    weeks = (raw['weeks'] as List)
        .map(
          (w) => (w as List)
              .map((d) => ProgDay.fromJson(d as Map<String, dynamic>))
              .toList(),
        )
        .toList();
    _p = await SharedPreferences.getInstance();
    _readLogs();
  }

  void _readLogs() {
    logs = {};
    final s = _p.getString(meta.logsKey);
    if (s != null) {
      logs = (jsonDecode(s) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, DayLog.fromJson(v as Map<String, dynamic>)),
      );
    }
    _doneCounts
      ..clear()
      ..addAll(logs.map((k, v) => MapEntry(k, v.doneSets)));
    swapRules = [];
    final r = _p.getString(_rulesKey);
    if (r != null) {
      swapRules = (jsonDecode(r) as List)
          .map((e) => SwapRule.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    pairRules = [];
    final pr = _p.getString(_pairsKey);
    if (pr != null) {
      pairRules = (jsonDecode(pr) as List)
          .map((e) => SwapRule.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  }

  // ---------- Exercise swaps ----------
  Map<String, int>? _indexCache;
  int dayIndex(ProgDay d) =>
      (_indexCache ??= {
        for (final (i, x) in allDays.indexed) x.key: i,
      })[d.key] ??
      0;

  /// The exercise actually being done at this slot, plus where a swap came from (if any).
  ({String name, SwapScope? scope, String original}) exerciseAt(
    ProgDay d,
    int g,
    int e,
  ) {
    final original = d.groups[g].exercises[e].name;
    final perDay = logs[d.key]?.swaps['$g.$e'];
    if (perDay != null)
      return (name: perDay, scope: SwapScope.workout, original: original);
    final i = dayIndex(d);
    for (final r in swapRules.reversed) {
      if (r.covers(i) && r.from.toLowerCase() == original.toLowerCase()) {
        return (name: r.to, scope: SwapScope.program, original: original);
      }
    }
    return (name: original, scope: null, original: original);
  }

  String nameAt(ProgDay d, int g, int e) => exerciseAt(d, g, e).name;

  void _saveRules() => _p.setString(
    _rulesKey,
    jsonEncode(swapRules.map((r) => r.toJson()).toList()),
  );

  /// Swap the exercise at this slot, for this workout only or from here to the end of the program.
  void swapExercise(
    ProgDay d,
    int g,
    int e,
    String to, {
    required bool restOfProgram,
  }) {
    final original = d.groups[g].exercises[e].name;
    if (restOfProgram) {
      logs[d.key]?.swaps.remove('$g.$e');
      final i = dayIndex(d);
      // A new rule from here supersedes older rules for the same exercise from this point on.
      for (final r in swapRules) {
        if (r.from.toLowerCase() == original.toLowerCase() && r.covers(i))
          r.end = i;
      }
      swapRules.removeWhere((r) => r.end != null && r.end! <= r.start);
      if (to.toLowerCase() != original.toLowerCase())
        swapRules.add(SwapRule(original, to, i));
      _saveRules();
    } else {
      if (to.toLowerCase() == original.toLowerCase()) {
        logs[d.key]?.swaps.remove('$g.$e');
      } else {
        logFor(d).swaps['$g.$e'] = to;
      }
    }
    save();
  }

  /// Undo the swap shown at this slot. A rest-of-program swap is undone from this day onward;
  /// earlier workouts keep the exercise you actually did.
  void undoSwap(ProgDay d, int g, int e) {
    final info = exerciseAt(d, g, e);
    if (info.scope == SwapScope.workout) {
      logs[d.key]?.swaps.remove('$g.$e');
    } else if (info.scope == SwapScope.program) {
      final i = dayIndex(d);
      for (final r in swapRules) {
        if (r.from.toLowerCase() == info.original.toLowerCase() && r.covers(i))
          r.end = i;
      }
      swapRules.removeWhere((r) => r.end != null && r.end! <= r.start);
      _saveRules();
    }
    save();
  }

  /// Exercise names used as swaps or superset partners before (for "Used before" hints).
  Set<String> get usedSwapNames => {
    for (final l in logs.values) ...l.swaps.values.map((v) => v.toLowerCase()),
    for (final l in logs.values) ...l.pairs.values.map((v) => v.toLowerCase()),
    for (final r in swapRules) r.to.toLowerCase(),
    for (final r in pairRules) r.to.toLowerCase(),
  };

  // ---------- Added supersets ----------
  /// The program's own supersets and circuits: done round by round with one tick and one rest.
  static bool isSupersetGroup(ProgGroup g) {
    final n = g.name.toLowerCase();
    return g.exercises.length > 1 &&
        (n.startsWith('superset') || n.startsWith('circuit'));
  }

  /// Superset partner added to this slot, if any.
  ({String name, SwapScope scope})? partnerAt(ProgDay d, int g, int e) {
    if (isSupersetGroup(d.groups[g])) return null;
    final perDay = logs[d.key]?.pairs['$g.$e'];
    if (perDay != null) return (name: perDay, scope: SwapScope.workout);
    final original = d.groups[g].exercises[e].name.toLowerCase();
    final i = dayIndex(d);
    for (final r in pairRules.reversed) {
      if (r.covers(i) && r.from.toLowerCase() == original)
        return (name: r.to, scope: SwapScope.program);
    }
    return null;
  }

  void _savePairs() => _p.setString(
    _pairsKey,
    jsonEncode(pairRules.map((r) => r.toJson()).toList()),
  );

  void _endPairRules(String original, int i) {
    for (final r in pairRules) {
      if (r.from.toLowerCase() == original.toLowerCase() && r.covers(i))
        r.end = i;
    }
    pairRules.removeWhere((r) => r.end != null && r.end! <= r.start);
  }

  /// Add [partner] as a superset with the exercise at this slot.
  void addPartner(
    ProgDay d,
    int g,
    int e,
    String partner, {
    required bool restOfProgram,
  }) {
    final original = d.groups[g].exercises[e].name;
    if (restOfProgram) {
      logs[d.key]?.pairs.remove('$g.$e');
      final i = dayIndex(d);
      _endPairRules(original, i);
      pairRules.add(SwapRule(original, partner, i));
      _savePairs();
    } else {
      logFor(d).pairs['$g.$e'] = partner;
    }
    save();
  }

  /// Remove the added superset. A rest-of-program one is removed from this day onward.
  void removePartner(ProgDay d, int g, int e) {
    final info = partnerAt(d, g, e);
    if (info == null) return;
    if (info.scope == SwapScope.workout) {
      logs[d.key]?.pairs.remove('$g.$e');
    } else {
      _endPairRules(d.groups[g].exercises[e].name, dayIndex(d));
      _savePairs();
    }
    logs[d.key]?.sets.remove('$g.$e.p');
    save();
  }

  /// Sets for the added superset partner (same count as the exercise it is paired with).
  List<SetLog> partnerSetsFor(ProgDay d, int g, int e) {
    final ex = d.groups[g].exercises[e];
    final list = logFor(d).sets.putIfAbsent('$g.$e.p', () => []);
    while (list.length < ex.setCount) {
      list.add(SetLog());
    }
    return list;
  }

  /// Every (set key, exercise name) logged in a day, partners included.
  Iterable<(String, String)> _slots(ProgDay d) sync* {
    for (var g = 0; g < d.groups.length; g++) {
      for (var e = 0; e < d.groups[g].exercises.length; e++) {
        yield ('$g.$e', nameAt(d, g, e));
        final p = partnerAt(d, g, e);
        if (p != null) yield ('$g.$e.p', p.name);
      }
    }
  }

  /// Re-read logged progress after a backup restore.
  Future<void> reload() async {
    await _p.reload();
    _readLogs();
    notifyListeners();
  }

  List<ProgDay> get allDays => [for (final w in weeks) ...w];
  int get totalDays => allDays.length;
  int get blockCount => (weeks.length / meta.weeksPerBlock).ceil();
  int blockOf(int week) => (week - 1) ~/ meta.weeksPerBlock + 1;
  int get completedCount =>
      logs.values.where((l) => l.completed != null).length;
  bool isDone(ProgDay d) => logs[d.key]?.completed != null;

  /// A workout you've started (ticked a set) but not finished; the latest one if several.
  ProgDay? get inProgress {
    ProgDay? best;
    int bestAt = 0;
    for (final d in allDays) {
      final l = logs[d.key];
      if (l == null || l.completed != null || l.started == null) continue;
      if (l.started! > bestAt) {
        bestAt = l.started!;
        best = d;
      }
    }
    return best;
  }

  ProgDay? get nextDay {
    for (final d in allDays) {
      if (!isDone(d)) return d;
    }
    return null;
  }

  DayLog logFor(ProgDay d) => logs.putIfAbsent(d.key, () => DayLog());

  List<SetLog> setsFor(ProgDay d, int g, int e) {
    final ex = d.groups[g].exercises[e];
    final list = logFor(d).sets.putIfAbsent('$g.$e', () => []);
    while (list.length < ex.setCount) {
      list.add(SetLog());
    }
    return list;
  }

  void save() {
    // Session timing: starts at the first ticked set, tracks the latest tick.
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final MapEntry(:key, value: l) in logs.entries) {
      final done = l.doneSets;
      if (l.completed == null) {
        if (done == 0) {
          l.started = null;
          l.lastTick = null;
        } else {
          l.started ??= now;
          if (done > (_doneCounts[key] ?? 0) || l.lastTick == null)
            l.lastTick = now;
        }
      }
      _doneCounts[key] = done;
    }
    logs.removeWhere(
      (k, v) =>
          v.completed == null &&
          !_hasAddedSets(k, v) &&
          v.note.isEmpty &&
          v.feel == null &&
          v.swaps.isEmpty &&
          v.pairs.isEmpty &&
          v.sets.values.every(
            (l) => l.every((s) => !s.done && s.kg == null && s.reps.isEmpty),
          ),
    );
    _p.setString(
      meta.logsKey,
      jsonEncode(logs.map((k, v) => MapEntry(k, v.toJson()))),
    );
    notifyListeners();
  }

  /// Sets added beyond the program count are kept even while still blank.
  bool _hasAddedSets(String key, DayLog v) {
    for (final d in allDays) {
      if (d.key != key) continue;
      for (final MapEntry(key: k, value: l) in v.sets.entries) {
        final p = k.split('.');
        final g = int.tryParse(p[0]), e = int.tryParse(p[1]);
        if (g == null || e == null || p.length != 2) continue;
        if (g < d.groups.length &&
            e < d.groups[g].exercises.length &&
            l.length > d.groups[g].exercises[e].setCount)
          return true;
      }
    }
    return false;
  }

  void setNote(ProgDay d, String note) {
    logFor(d).note = note;
    save();
  }

  void setFeel(ProgDay d, int? feel) {
    logFor(d).feel = feel;
    save();
  }

  void setCompleted(ProgDay d, String? date) {
    final l = logFor(d);
    l.completed = date;
    l.duration = date == null ? null : _sessionSeconds(l);
    save();
  }

  /// First tick to finish. If Finish was tapped long after the last tick
  /// (forgot to finish), count to the last tick instead.
  int? _sessionSeconds(DayLog l) {
    final start = l.started;
    if (start == null) return null;
    var end = DateTime.now().millisecondsSinceEpoch;
    final last = l.lastTick;
    if (last != null && end - last > 30 * 60 * 1000) end = last;
    return ((end - start) / 1000).round();
  }

  /// Logged sets for an exercise name in earlier program days (most recent first).
  ({ProgDay day, List<SetLog> sets})? previous(String name, ProgDay before) {
    final days = allDays;
    final idx = days.indexWhere((d) => d.key == before.key);
    for (var i = idx - 1; i >= 0; i--) {
      final d = days[i];
      final log = logs[d.key];
      if (log == null) continue;
      for (final (key, n) in _slots(d)) {
        if (n.toLowerCase() != name.toLowerCase()) continue;
        final s = log.sets[key]
            ?.where((x) => x.kg != null || x.reps.isNotEmpty)
            .toList();
        if (s != null && s.isNotEmpty) return (day: d, sets: s);
      }
    }
    return null;
  }

  /// Heaviest logged kg per week for a key lift (null where nothing logged).
  List<double?> topWeightByWeek(List<String> names) {
    final lower = names.map((n) => n.toLowerCase()).toSet();
    return [
      for (final w in weeks)
        () {
          double? best;
          for (final d in w) {
            final log = logs[d.key];
            if (log == null) continue;
            for (final (key, n) in _slots(d)) {
              if (!lower.contains(n.toLowerCase())) continue;
              for (final s in log.sets[key] ?? <SetLog>[]) {
                if (s.kg != null && (best == null || s.kg! > best)) best = s.kg;
              }
            }
          }
          return best;
        }(),
    ];
  }

  void reset() {
    logs.clear();
    swapRules.clear();
    _saveRules();
    pairRules.clear();
    _savePairs();
    save();
  }
}

/// All programs plus which one is active.
class Programs extends ChangeNotifier {
  final List<ProgramStore> all = [for (final m in programs) ProgramStore(m)];
  late SharedPreferences _p;
  int _active = 0;

  Future<void> load() async {
    for (final p in all) {
      await p.load();
    }
    _p = await SharedPreferences.getInstance();
    _readActive();
  }

  void _readActive() {
    final id = _p.getString('activeProgram');
    final i = all.indexWhere((p) => p.meta.id == id);
    _active = i < 0 ? 0 : i;
  }

  ProgramStore get active => all[_active];

  void setActive(String id) {
    final i = all.indexWhere((p) => p.meta.id == id);
    if (i < 0) return;
    _active = i;
    _p.setString('activeProgram', id);
    notifyListeners();
  }

  /// Re-read everything after a backup restore.
  Future<void> reload() async {
    for (final p in all) {
      await p.reload();
    }
    await _p.reload();
    _readActive();
    notifyListeners();
  }
}
