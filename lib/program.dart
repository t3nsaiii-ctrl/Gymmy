import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ---------- Program definition (loaded from assets/get_lean.json) ----------

class ProgExercise {
  final String name, notes, wuSets, wuReps, sets, reps, rpe, tempo, rest;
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
    final nums = RegExp(r'\d+').allMatches(sets).map((m) => int.parse(m.group(0)!)).toList();
    if (nums.isEmpty) return 1;
    return nums.last.clamp(1, 12);
  }

  /// Target reps for set [i] when the program lists them per set
  /// ("Set 1 - 10 reps Set 2 - 8 reps ..."), otherwise the overall reps text.
  String targetFor(int i) {
    final per = RegExp(r'Set\s*(\d+)\s*-\s*([^S]+?)(?=\s*Set\s*\d|$)').allMatches(reps);
    for (final m in per) {
      if (int.parse(m.group(1)!) == i + 1) return m.group(2)!.trim();
    }
    return reps;
  }

  /// Short reps label: "15, 10, 8, 5 reps" when the program lists reps per set.
  String get repsLabel {
    if (!RegExp(r'Set\s*1\s*-').hasMatch(reps)) return reps;
    final t = [for (var i = 0; i < setCount; i++) targetFor(i).replaceAll(RegExp(r'\s*reps?'), '')];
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
  if (t.contains('min') || (t.contains('repeat') && !RegExp(r'\d+\s*s').hasMatch(t))) {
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
  int get wave => (week - 1) ~/ 3 + 1;
}

const waveFocus = {
  1: 'Foundation: slow tempo on the big barbell lifts, lighter weights and lower volume. '
      'Learn the movements; each week builds to the hardest week 3.',
  2: 'Pause squats and pause bench to build strength at the sticking point. '
      'Drop sets appear in accessories, and the met con is a descending-rep circuit (10 down to 1).',
  3: 'Wave loading on the main lifts (heavier repeats of a rep pair, then a back-off set). '
      'Steady-state treadmill work plus a building-rep circuit.',
  4: 'Power work: reps drop as weight climbs each set, with an optional new 1–3 rep max in week 12. '
      'Contrast sets (slow reps into fast reps) and a 1-mile run finisher.',
};

/// Main lifts tracked across the program (display name → program exercise names).
const keyLifts = {
  'Squat': ['Barbell Squat', 'Barbell Pause Squat'],
  'Bench': ['Barbell Bench Press', 'Barbell Bench Press Pause on Chest'],
  'Deadlift': ['Barbell Deadlift'],
  'Overhead Press': ['Barbell Overhead Press', 'Standing Barbell Overhead Press'],
};

/// ---------- Logged progress ----------

class SetLog {
  double? kg;
  String reps;
  bool done;
  SetLog({this.kg, this.reps = '', this.done = false});
  List toJson() => [kg, reps, done];
  factory SetLog.fromJson(List j) =>
      SetLog(kg: (j[0] as num?)?.toDouble(), reps: j[1] as String, done: j[2] as bool);
}

class DayLog {
  String? completed; // yyyy-MM-dd
  final Map<String, List<SetLog>> sets; // "group.exercise" -> sets
  DayLog({this.completed, Map<String, List<SetLog>>? sets}) : sets = sets ?? {};
  Map<String, dynamic> toJson() => {
        'c': completed,
        's': sets.map((k, v) => MapEntry(k, v.map((s) => s.toJson()).toList())),
      };
  factory DayLog.fromJson(Map<String, dynamic> j) => DayLog(
        completed: j['c'] as String?,
        sets: (j['s'] as Map<String, dynamic>).map((k, v) =>
            MapEntry(k, (v as List).map((s) => SetLog.fromJson(s as List)).toList())),
      );
}

class ProgramStore extends ChangeNotifier {
  late List<List<ProgDay>> weeks;
  late SharedPreferences _p;
  Map<String, DayLog> logs = {};

  Future<void> load() async {
    final raw = jsonDecode(await rootBundle.loadString('assets/get_lean.json'));
    weeks = (raw['weeks'] as List)
        .map((w) => (w as List).map((d) => ProgDay.fromJson(d as Map<String, dynamic>)).toList())
        .toList();
    _p = await SharedPreferences.getInstance();
    _readLogs();
  }

  void _readLogs() {
    logs = {};
    final s = _p.getString('getlean_logs');
    if (s != null) {
      logs = (jsonDecode(s) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, DayLog.fromJson(v as Map<String, dynamic>)));
    }
  }

  /// Re-read logged progress after a backup restore.
  Future<void> reload() async {
    await _p.reload();
    _readLogs();
    notifyListeners();
  }

  List<ProgDay> get allDays => [for (final w in weeks) ...w];
  int get completedCount => logs.values.where((l) => l.completed != null).length;
  bool isDone(ProgDay d) => logs[d.key]?.completed != null;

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
    logs.removeWhere((k, v) =>
        v.completed == null &&
        v.sets.values.every((l) => l.every((s) => !s.done && s.kg == null && s.reps.isEmpty)));
    _p.setString('getlean_logs', jsonEncode(logs.map((k, v) => MapEntry(k, v.toJson()))));
    notifyListeners();
  }

  void setCompleted(ProgDay d, String? date) {
    logFor(d).completed = date;
    save();
  }

  /// Logged sets for an exercise name in earlier program days (most recent first).
  ({ProgDay day, List<SetLog> sets})? previous(String name, ProgDay before) {
    final days = allDays;
    final idx = days.indexWhere((d) => d.key == before.key);
    for (var i = idx - 1; i >= 0; i--) {
      final d = days[i];
      final log = logs[d.key];
      if (log == null) continue;
      for (var g = 0; g < d.groups.length; g++) {
        for (var e = 0; e < d.groups[g].exercises.length; e++) {
          if (d.groups[g].exercises[e].name.toLowerCase() != name.toLowerCase()) continue;
          final s = log.sets['$g.$e']?.where((x) => x.kg != null || x.reps.isNotEmpty).toList();
          if (s != null && s.isNotEmpty) return (day: d, sets: s);
        }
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
            for (var g = 0; g < d.groups.length; g++) {
              for (var e = 0; e < d.groups[g].exercises.length; e++) {
                if (!lower.contains(d.groups[g].exercises[e].name.toLowerCase())) continue;
                for (final s in log.sets['$g.$e'] ?? <SetLog>[]) {
                  if (s.kg != null && (best == null || s.kg! > best)) best = s.kg;
                }
              }
            }
          }
          return best;
        }()
    ];
  }

  void reset() {
    logs.clear();
    save();
  }
}
