import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Alternatives grouped by movement. The first group whose keywords match wins.
const _alternatives = <(List<String>, List<String>)>[
  (['incline'], ['Incline Dumbbell Press', 'Incline Machine Press', 'Incline Smith Machine Press', 'Incline Push Up']),
  (['bench', 'chest press', 'push up', 'push-up'],
      ['Dumbbell Bench Press', 'Machine Chest Press', 'Smith Machine Bench Press', 'Push Up']),
  (['fly', 'flye', 'pec deck'], ['Cable Chest Fly', 'Pec Deck Machine', 'Dumbbell Chest Fly']),
  (['dip'], ['Machine Dip', 'Bench Dip', 'Close Grip Push Up', 'Cable Tricep Pushdown']),
  (['leg press'], ['Hack Squat', 'Goblet Squat', 'Smith Machine Squat']),
  (['leg extension'], ['Goblet Squat', 'Spanish Squat', 'Sissy Squat']),
  (['leg curl', 'glute-ham', 'glute ham', 'nordic'],
      ['Seated Leg Curl', 'Lying Leg Curl', 'Swiss Ball Leg Curl', 'Nordic Curl']),
  (['split squat', 'lunge', 'step up', 'step-up'],
      ['Reverse Lunge', 'Bulgarian Split Squat', 'Dumbbell Step Up', 'Leg Press']),
  (['squat'], ['Goblet Squat', 'Leg Press', 'Smith Machine Squat', 'Hack Squat']),
  (['hip thrust', 'glute bridge', 'bridge'], ['Smith Machine Hip Thrust', 'Glute Bridge', 'Cable Pull Through']),
  (['deadlift', 'rdl', 'romanian'],
      ['Dumbbell Romanian Deadlift', 'Trap Bar Deadlift', 'Kettlebell Deadlift', 'Cable Pull Through']),
  (['calf'], ['Standing Calf Raise', 'Seated Calf Raise', 'Leg Press Calf Raise']),
  (['pulldown', 'pull down', 'pull up', 'pull-up', 'chin'],
      ['Lat Pulldown', 'Assisted Pull Up', 'Single Arm Cable Pulldown', 'Straight Arm Pulldown']),
  (['face pull', 'reverse fly', 'rear delt'], ['Band Pull Apart', 'Reverse Pec Deck', 'Dumbbell Reverse Fly']),
  (['upright row', 'shrug'], ['Cable Upright Row', 'Dumbbell Shrug', 'Dumbbell Lateral Raise']),
  (['row'], ['Seated Cable Row', 'Chest Supported Dumbbell Row', 'Machine Row', 'One Arm Dumbbell Row']),
  (['lateral raise'], ['Cable Lateral Raise', 'Machine Lateral Raise', 'Dumbbell Lateral Raise']),
  (['shoulder press', 'overhead press', 'military'],
      ['Dumbbell Shoulder Press', 'Machine Shoulder Press', 'Arnold Press', 'Landmine Press']),
  (['tricep', 'skull', 'pushdown', 'extension'],
      ['Cable Tricep Pushdown', 'Overhead Cable Extension', 'Dumbbell Skull Crusher', 'Close Grip Push Up']),
  (['curl'], ['Dumbbell Curl', 'Cable Curl', 'EZ Bar Curl', 'Hammer Curl']),
  (['plank', 'hollow', 'crunch', 'sit up', 'leg raise', 'palloff', 'mountain climber', 'core'],
      ['Dead Bug', 'Plank', 'Hanging Knee Raise', 'Cable Crunch']),
  (['treadmill', 'bike', 'run', 'rower', 'walk'], ['Exercise Bike', 'Rower', 'Elliptical', 'Incline Walk']),
];

List<String> swapSuggestions(String name) {
  final n = name.toLowerCase();
  for (final (keys, alts) in _alternatives) {
    if (keys.any(n.contains)) {
      return [for (final a in alts) if (a.toLowerCase() != n) a];
    }
  }
  return const [];
}

/// Short equipment hint from the exercise name.
String equipmentOf(String name) {
  final n = name.toLowerCase();
  if (n.contains('dumbbell')) return 'Dumbbells';
  if (n.contains('kettlebell')) return 'Kettlebell';
  if (n.contains('smith')) return 'Smith machine';
  if (n.contains('cable') || n.contains('pulldown') || n.contains('pull through')) return 'Cable';
  if (n.contains('machine') || n.contains('press machine') || n.contains('pec deck') || n.contains('leg press') ||
      n.contains('hack') || n.contains('leg curl') || n.contains('bike') || n.contains('rower') ||
      n.contains('elliptical')) {
    return 'Machine';
  }
  if (n.contains('band')) return 'Band';
  const bodyweight = ['push up', 'pull up', 'plank', 'dead bug', 'knee raise', 'nordic', 'sissy', 'spanish squat',
      'bench dip', 'glute bridge', 'incline walk'];
  if (bodyweight.any(n.contains)) return 'Bodyweight';
  if (n.contains('barbell') || n.contains('ez bar') || n.contains('trap bar') || n.contains('landmine')) {
    return 'Barbell';
  }
  return 'Any equipment';
}

/// Result of the swap sheet.
typedef SwapChoice = ({String name, bool restOfProgram});

Future<SwapChoice?> showSwapSheet(BuildContext context,
    {required String current, required Set<String> usedBefore}) {
  return showModalBottomSheet<SwapChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SwapSheet(current: current, usedBefore: usedBefore),
  );
}

class _SwapSheet extends StatefulWidget {
  final String current;
  final Set<String> usedBefore;
  const _SwapSheet({required this.current, required this.usedBefore});
  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  bool _rest = false;
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _pick(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    Navigator.pop(context, (name: n, restOfProgram: _rest));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final options = swapSuggestions(widget.current);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Swap ${widget.current}', style: tt.headlineSmall),
              Text('Same sets, reps and rest.', style: tt.bodySmall),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Just this workout')),
                    ButtonSegment(value: true, label: Text('Rest of program')),
                  ],
                  selected: {_rest},
                  onSelectionChanged: (s) => setState(() => _rest = s.first),
                ),
              ),
              if (options.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Suggested', style: tt.labelMedium?.copyWith(color: C.dust)),
                const SizedBox(height: 6),
                for (final o in options) ...[
                  Material(
                    color: C.steel,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _pick(o),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(o, style: tt.titleSmall),
                              Text(equipmentOf(o), style: tt.labelSmall),
                            ]),
                          ),
                          if (widget.usedBefore.contains(o.toLowerCase()))
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text('Used before', style: tt.labelSmall?.copyWith(color: C.yellow)),
                            ),
                          const Icon(Icons.chevron_right, color: C.dust, size: 20),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ],
              const SizedBox(height: 10),
              Text('Or type your own', style: tt.labelMedium?.copyWith(color: C.dust)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _c,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(hintText: 'Exercise name'),
                    onSubmitted: _pick,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: () => _pick(_c.text), child: const Text('Use')),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
