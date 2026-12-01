import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'food.dart';
import 'notifications.dart';
import 'photo_store.dart';

export 'photo_store.dart' show CheckIn;

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
DateTime parseDay(String k) => DateFormat('yyyy-MM-dd').parse(k);

const poses = ['front', 'side', 'back'];

class SetEntry {
  double kg;
  int reps;
  SetEntry(this.kg, this.reps);
  Map<String, dynamic> toJson() => {'kg': kg, 'reps': reps};
  factory SetEntry.fromJson(Map<String, dynamic> j) =>
      SetEntry((j['kg'] as num).toDouble(), j['reps'] as int);
}

class Exercise {
  String name;
  List<SetEntry> sets;
  Exercise(this.name, [List<SetEntry>? sets]) : sets = sets ?? [];
  Map<String, dynamic> toJson() => {
    'name': name,
    'sets': sets.map((s) => s.toJson()).toList(),
  };
  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
    j['name'] as String,
    (j['sets'] as List)
        .map((s) => SetEntry.fromJson(s as Map<String, dynamic>))
        .toList(),
  );
}

class AppStore extends ChangeNotifier {
  late SharedPreferences _p;
  final PhotoStore photos = PhotoStore.create();
  final FoodStore food = FoodStore();
  List<CheckIn> checkInList = [];
  final Map<String, Future<Uint8List?>> _photoCache = {};
  Map<String, List<Exercise>> workouts = {};
  Map<String, double> weights = {};
  int restSeconds = 90;
  double? goalWeight;
  Map<String, Map<String, dynamic>> dayNotes =
      {}; // free-log day -> {n: note, f: feel}
  bool weighReminderOn = false;
  int weighReminderMinutes = 7 * 60 + 30; // 7:30 am

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    _readPrefs();
    await food.load(_p);
    try {
      await photos.init();
      checkInList = await photos.list();
    } catch (e) {
      debugPrint('Photo storage unavailable: $e');
    }
  }

  /// Re-read everything after a backup restore.
  Future<void> reload() async {
    await _p.reload();
    _readPrefs();
    food.read();
    _photoCache.clear();
    checkInList = await photos.list();
    notifyListeners();
    await syncReminders();
  }

  DateTime? get lastBackup {
    final s = _p.getString('lastBackup');
    return s == null ? null : DateTime.tryParse(s);
  }

  void markBackedUp() {
    _p.setString('lastBackup', DateTime.now().toIso8601String());
    notifyListeners();
  }

  void _readPrefs() {
    workouts = {};
    weights = {};
    dayNotes = {};
    final dn = _p.getString('dayNotes');
    if (dn != null) {
      dayNotes = (jsonDecode(dn) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
      );
    }
    final w = _p.getString('workouts');
    if (w != null) {
      final m = jsonDecode(w) as Map<String, dynamic>;
      workouts = m.map(
        (k, v) => MapEntry(
          k,
          (v as List)
              .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
    }
    final wt = _p.getString('weights');
    if (wt != null) {
      final m = jsonDecode(wt) as Map<String, dynamic>;
      weights = m.map((k, v) => MapEntry(k, (v as num).toDouble()));
    }
    restSeconds = _p.getInt('restSeconds') ?? 90;
    weighReminderOn = _p.getBool('weighReminderOn') ?? false;
    weighReminderMinutes = _p.getInt('weighReminderMinutes') ?? 7 * 60 + 30;
    goalWeight = _p.getDouble('goalWeight');
  }

  Future<void> _saveWorkouts() async {
    workouts.removeWhere((k, v) => v.isEmpty);
    await _p.setString(
      'workouts',
      jsonEncode(
        workouts.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
      ),
    );
  }

  // ---------- Workouts ----------
  List<Exercise> workoutFor(String day) => workouts[day] ?? [];

  void addExercise(String day, String name) {
    workouts.putIfAbsent(day, () => []).add(Exercise(name.trim()));
    _saveWorkouts();
    notifyListeners();
  }

  void removeExercise(String day, int i) {
    workouts[day]?.removeAt(i);
    _saveWorkouts();
    notifyListeners();
  }

  void addSet(String day, int i, SetEntry s) {
    workouts[day]![i].sets.add(s);
    _saveWorkouts();
    notifyListeners();
  }

  void removeSet(String day, int i, int s) {
    workouts[day]![i].sets.removeAt(s);
    _saveWorkouts();
    notifyListeners();
  }

  List<String> get knownExercises {
    final names = <String>{};
    for (final list in workouts.values) {
      for (final e in list) {
        names.add(e.name);
      }
    }
    final l = names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return l;
  }

  /// Most recent set logged for an exercise (used to pre-fill the next set).
  SetEntry? lastSetFor(String name) {
    final days = workouts.keys.toList()..sort();
    for (final d in days.reversed) {
      for (final e in workouts[d]!.reversed) {
        if (e.name.toLowerCase() == name.toLowerCase() && e.sets.isNotEmpty) {
          return e.sets.last;
        }
      }
    }
    return null;
  }

  /// Summary of the previous session for this exercise before [day].
  String? previousSummary(String name, String day) {
    final days = workouts.keys.where((d) => d.compareTo(day) < 0).toList()
      ..sort();
    for (final d in days.reversed) {
      for (final e in workouts[d]!) {
        if (e.name.toLowerCase() == name.toLowerCase() && e.sets.isNotEmpty) {
          final sets = e.sets.map((s) => '${fmtKg(s.kg)}×${s.reps}').join(', ');
          return 'Last time (${DateFormat('d MMM').format(parseDay(d))}): $sets';
        }
      }
    }
    return null;
  }

  void setRest(int s) {
    restSeconds = s;
    _p.setInt('restSeconds', s);
    notifyListeners();
  }

  // ---------- Body weight ----------
  void setWeight(String day, double kg) {
    weights[day] = kg;
    _p.setString('weights', jsonEncode(weights));
    notifyListeners();
    syncReminders();
  }

  void removeWeight(String day) {
    weights.remove(day);
    _p.setString('weights', jsonEncode(weights));
    notifyListeners();
  }

  /// Reschedule the morning weigh-in reminders (skips today once logged).
  Future<void> syncReminders() => RestNotifier.instance.syncWeighIns(
    enabled: weighReminderOn,
    minutes: weighReminderMinutes,
    loggedToday: weights.containsKey(dayKey(DateTime.now())),
  );

  Future<void> setWeighReminder({required bool on, int? minutes}) async {
    weighReminderOn = on;
    if (minutes != null) weighReminderMinutes = minutes;
    await _p.setBool('weighReminderOn', on);
    await _p.setInt('weighReminderMinutes', weighReminderMinutes);
    if (on) await RestNotifier.instance.ensurePermission();
    notifyListeners();
    await syncReminders();
  }

  String noteFor(String day) => dayNotes[day]?['n'] as String? ?? '';
  int? feelFor(String day) => dayNotes[day]?['f'] as int?;

  void _saveDayNotes() {
    dayNotes.removeWhere(
      (k, v) => (v['n'] as String? ?? '').isEmpty && v['f'] == null,
    );
    _p.setString('dayNotes', jsonEncode(dayNotes));
  }

  void setDayNote(String day, String note) {
    dayNotes.putIfAbsent(day, () => {})['n'] = note;
    _saveDayNotes();
  }

  void setDayFeel(String day, int? feel) {
    dayNotes.putIfAbsent(day, () => {})['f'] = feel;
    _saveDayNotes();
    notifyListeners();
  }

  void setGoal(double? kg) {
    goalWeight = kg;
    if (kg == null) {
      _p.remove('goalWeight');
    } else {
      _p.setDouble('goalWeight', kg);
    }
    notifyListeners();
  }

  List<MapEntry<DateTime, double>> get weightSeries {
    final l =
        weights.entries.map((e) => MapEntry(parseDay(e.key), e.value)).toList()
          ..sort((a, b) => a.key.compareTo(b.key));
    return l;
  }

  // ---------- Progress photos ----------
  List<CheckIn> checkIns() => checkInList;

  Future<void> refreshPhotos() async {
    checkInList = await photos.list();
    notifyListeners();
  }

  String newCheckInId() => checkInIdFmt.format(DateTime.now());

  Future<Uint8List?> photoBytes(String id, String pose) =>
      _photoCache.putIfAbsent('$id/$pose', () => photos.read(id, pose));

  Future<void> savePhoto(String id, String pose, Uint8List bytes) async {
    await photos.save(id, pose, bytes);
    RestNotifier.instance.cancelPhotoReminder();
    _photoCache['$id/$pose'] = Future.value(bytes);
    await refreshPhotos();
  }

  Future<void> deletePhoto(String id, String pose) async {
    await photos.deletePose(id, pose);
    _photoCache.remove('$id/$pose');
    await refreshPhotos();
  }

  /// Most recent check-in that has [pose], optionally skipping one check-in.
  CheckIn? latestWith(String pose, {String? excludingId}) {
    for (final c in checkInList) {
      if (c.id != excludingId && c.has(pose)) return c;
    }
    return null;
  }

  Future<void> deleteCheckIn(CheckIn c) async {
    await photos.delete(c.id);
    _photoCache.removeWhere((k, _) => k.startsWith('${c.id}/'));
    await refreshPhotos();
  }
}

/// "52 min", "1 h 5 min".
String fmtDuration(int seconds) {
  final m = (seconds / 60).round();
  if (m < 60) return '${m < 1 ? 1 : m} min';
  return '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}';
}

String fmtKg(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
