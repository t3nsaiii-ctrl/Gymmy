import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 1 = weak ... 6 = good and strong.
const feelScale = [
  ('😫', 'Wiped out'),
  ('😓', 'Weak'),
  ('😕', 'Meh'),
  ('🙂', 'Okay'),
  ('😄', 'Good'),
  ('💪', 'Strong'),
];

String? feelEmoji(int? f) =>
    f == null || f < 1 || f > 6 ? null : feelScale[f - 1].$1;

/// "How did it feel?" emoji scale plus a notes box, for one workout day.
class FeelAndNotes extends StatefulWidget {
  final int? feel;
  final String note;
  final ValueChanged<int?> onFeel;
  final ValueChanged<String> onNote;
  const FeelAndNotes({
    super.key,
    required this.feel,
    required this.note,
    required this.onFeel,
    required this.onNote,
  });
  @override
  State<FeelAndNotes> createState() => _FeelAndNotesState();
}

class _FeelAndNotesState extends State<FeelAndNotes> {
  late final _c = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final f = widget.feel;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('How did it feel?', style: tt.titleMedium),
              const Spacer(),
              if (f != null)
                Text(
                  feelScale[f - 1].$2,
                  style: tt.labelMedium?.copyWith(
                    color: C.yellow,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 1; i <= 6; i++) ...[
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: f == i,
                    label: '${feelScale[i - 1].$2}, $i of 6',
                    child: Material(
                      color: f == i ? C.steel : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: f == i ? C.yellow : C.rim,
                          width: f == i ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onFeel(f == i ? null : i),
                        child: SizedBox(
                          height: 52,
                          child: Center(
                            child: AnimatedScale(
                              scale: f == i ? 1.18 : (f == null ? 1.0 : 0.9),
                              duration: const Duration(milliseconds: 160),
                              child: Opacity(
                                opacity: f == null || f == i ? 1 : 0.45,
                                child: Text(
                                  feelScale[i - 1].$1,
                                  style: const TextStyle(fontSize: 26),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (i < 6) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Weak', style: tt.labelSmall),
              const Spacer(),
              Text('Good and strong', style: tt.labelSmall),
            ],
          ),
          const SizedBox(height: 16),
          Text('Notes', style: tt.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _c,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Energy, sleep, form cues, what to change next time…',
            ),
            onChanged: widget.onNote,
          ),
        ],
      ),
    );
  }
}
