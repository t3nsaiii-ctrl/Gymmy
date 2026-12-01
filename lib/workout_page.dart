import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'feel_notes.dart';
import 'rest_timer.dart';
import 'store.dart';
import 'theme.dart';

class WorkoutPage extends StatefulWidget {
  final AppStore store;
  final RestTimer timer;
  const WorkoutPage({super.key, required this.store, required this.timer});
  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  DateTime _day = DateTime.now();
  AppStore get store => widget.store;

  String get _key => dayKey(_day);
  bool get _isToday => dayKey(DateTime.now()) == _key;

  void _shift(int d) => setState(() => _day = _day.add(Duration(days: d)));

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d != null) setState(() => _day = d);
  }

  Future<void> _addExercise() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _ExerciseDialog(known: store.knownExercises),
    );
    if (name != null && name.trim().isNotEmpty) store.addExercise(_key, name);
  }

  Future<void> _addSet(int i) async {
    final ex = store.workoutFor(_key)[i];
    final prefill = ex.sets.isNotEmpty
        ? ex.sets.last
        : store.lastSetFor(ex.name);
    final s = await showDialog<SetEntry>(
      context: context,
      builder: (_) => _SetDialog(exercise: ex.name, prefill: prefill),
    );
    if (s != null) store.addSet(_key, i, s);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.workoutFor(_key);
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 72,
            title: InkWell(
              onTap: _pickDay,
              borderRadius: BorderRadius.circular(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Free log',
                    style: tt.labelMedium?.copyWith(color: C.dust),
                  ),
                  Text(
                    _isToday ? 'Today' : DateFormat('EEE d MMM').format(_day),
                    style: numeral(32),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Previous day',
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Pick a date',
                onPressed: _pickDay,
                icon: const Icon(Icons.calendar_today, size: 20),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: _isToday ? null : () => _shift(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            backgroundColor: C.blue,
            onPressed: _addExercise,
            icon: const Icon(Icons.add),
            label: const Text('Add exercise'),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 100),
            children: [
              RestTimerCard(timer: widget.timer, store: store),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
                  child: Column(
                    children: [
                      const Icon(Icons.fitness_center, size: 40, color: C.rim),
                      const SizedBox(height: 12),
                      Text(
                        'Nothing logged ${_isToday ? 'today' : 'on this day'}',
                        style: tt.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add an exercise, log each set, then tap the timer to rest.',
                        style: tt.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              for (var i = 0; i < list.length; i++) _exerciseCard(list[i], i),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: FeelAndNotes(
                  key: ValueKey('free-notes-$_key'),
                  feel: store.feelFor(_key),
                  note: store.noteFor(_key),
                  onFeel: (f) => store.setDayFeel(_key, f),
                  onNote: (n) => store.setDayNote(_key, n),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _exerciseCard(Exercise ex, int i) {
    final tt = Theme.of(context).textTheme;
    final prev = store.previousSummary(ex.name, _key);
    final volume = ex.sets.fold<double>(0, (a, s) => a + s.kg * s.reps);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
        border: const Border(left: BorderSide(color: C.blue, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ex.name,
                  style: tt.titleMedium?.copyWith(fontSize: 17),
                ),
              ),
              if (ex.sets.isNotEmpty)
                Text('${fmtKg(volume)} kg total', style: tt.labelSmall),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'del') store.removeExercise(_key, i);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'del', child: Text('Delete exercise')),
                ],
              ),
            ],
          ),
          if (prev != null) Text(prev, style: tt.bodySmall),
          const SizedBox(height: 6),
          for (var s = 0; s < ex.sets.length; s++)
            InkWell(
              onLongPress: () => store.removeSet(_key, i, s),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${s + 1}',
                        style: numeral(20, color: C.dust, w: FontWeight.w600),
                      ),
                    ),
                    Text(fmtKg(ex.sets[s].kg), style: numeral(24)),
                    Text(
                      ' kg',
                      style: numeral(16, color: C.dust, w: FontWeight.w500),
                    ),
                    Text(
                      '  ×  ',
                      style: numeral(18, color: C.dust, w: FontWeight.w500),
                    ),
                    Text('${ex.sets[s].reps}', style: numeral(24)),
                    Text(
                      ' reps',
                      style: numeral(16, color: C.dust, w: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _addSet(i),
                icon: const Icon(Icons.add, size: 18, color: C.blue),
                label: const Text('Log set'),
              ),
              const SizedBox(width: 12),
              if (ex.sets.isNotEmpty)
                Flexible(
                  child: Text('Hold a set to delete it', style: tt.labelSmall),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExerciseDialog extends StatefulWidget {
  final List<String> known;
  const _ExerciseDialog({required this.known});
  @override
  State<_ExerciseDialog> createState() => _ExerciseDialogState();
}

class _ExerciseDialogState extends State<_ExerciseDialog> {
  final _c = TextEditingController();
  static const _defaults = [
    'Bench Press',
    'Squat',
    'Deadlift',
    'Overhead Press',
    'Barbell Row',
    'Pull-up',
    'Lat Pulldown',
    'Incline DB Press',
    'Leg Press',
    'Romanian Deadlift',
    'Bicep Curl',
    'Tricep Pushdown',
    'Lateral Raise',
  ];

  @override
  Widget build(BuildContext context) {
    final options = {
      ...widget.known,
      ..._defaults,
    }.where((n) => n.toLowerCase().contains(_c.text.toLowerCase())).toList();
    return AlertDialog(
      title: const Text('Add exercise'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _c,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Exercise name'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final n in options)
                    ListTile(
                      dense: true,
                      title: Text(n),
                      onTap: () => Navigator.pop(context, n),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _c.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _SetDialog extends StatefulWidget {
  final String exercise;
  final SetEntry? prefill;
  const _SetDialog({required this.exercise, this.prefill});
  @override
  State<_SetDialog> createState() => _SetDialogState();
}

class _SetDialogState extends State<_SetDialog> {
  late double kg = widget.prefill?.kg ?? 20;
  late int reps = widget.prefill?.reps ?? 8;

  Widget _stepper(
    String label,
    String value,
    VoidCallback minus,
    VoidCallback plus,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: C.dust),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: minus,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 90,
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: numeral(34),
              ),
            ),
            IconButton.filledTonal(
              onPressed: plus,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.exercise),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepper(
            'Weight (kg)',
            fmtKg(kg),
            () => setState(() => kg = (kg - 2.5).clamp(0, 999)),
            () => setState(() => kg += 2.5),
          ),
          const SizedBox(height: 16),
          _stepper(
            'Reps',
            '$reps',
            () => setState(() => reps = (reps - 1).clamp(0, 999)),
            () => setState(() => reps += 1),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, SetEntry(kg, reps)),
          child: const Text('Save set'),
        ),
      ],
    );
  }
}
