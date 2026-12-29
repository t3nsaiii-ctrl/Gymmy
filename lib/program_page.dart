import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import 'backup.dart';
import 'feel_notes.dart';
import 'keyboard_done.dart';
import 'notifications.dart';
import 'program.dart';
import 'rest_timer.dart';
import 'swap_sheet.dart';
import 'store.dart';
import 'theme.dart';

class ProgramPage extends StatelessWidget {
  final AppStore store;
  final Programs progs;
  final RestTimer timer;
  final ValueChanged<int> goToTab;
  const ProgramPage({
    super.key,
    required this.store,
    required this.progs,
    required this.timer,
    required this.goToTab,
  });

  void _open(BuildContext context, ProgramStore prog, ProgDay d) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ProgramDayPage(prog: prog, day: d, timer: timer, store: store),
        ),
      );

  Future<void> _menu(BuildContext context, ProgramStore prog, String v) async {
    if (v == 'guide') showGuide(context, prog.meta);
    if (v == 'backup') showBackupSheet(context, store, progs);
    if (v == 'switch') _pickProgram(context);
    if (v == 'reset') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reset program?'),
          content: Text(
            'This clears every logged set and completed day in ${prog.meta.title}. Your other programs, weight log and photos stay.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reset program'),
            ),
          ],
        ),
      );
      if (ok == true) prog.reset();
    }
  }

  void _pickProgram(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    showModalBottomSheet(
      useSafeArea: true,
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Text('Programs', style: tt.headlineSmall),
              ),
              for (final p in progs.all) ...[
                Material(
                  color: p == progs.active ? C.steel : C.mat,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: p == progs.active
                        ? const BorderSide(color: C.red, width: 2)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      progs.setActive(p.meta.id);
                      Navigator.pop(ctx);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.meta.title, style: numeral(26)),
                                const SizedBox(height: 2),
                                Text(p.meta.summary, style: tt.bodySmall),
                                const SizedBox(height: 10),
                                LinearProgressIndicator(
                                  value: p.completedCount / p.totalDays,
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${p.completedCount} of ${p.totalDays} workouts done',
                                  style: tt.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            p == progs.active
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: p == progs.active ? C.red : C.dust,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([progs, store, ...progs.all]),
      builder: (context, _) {
        final prog = progs.active;
        final meta = prog.meta;
        final next = prog.nextDay;
        // The workout to jump back into: one you've started, otherwise the next one.
        final current = prog.inProgress ?? next;
        final done = prog.completedCount;
        final wave = next == null ? prog.blockCount : prog.blockOf(next.week);
        final latestPhotos = store.checkIns().isEmpty
            ? null
            : store.checkIns().first.date;
        final photosRecent =
            latestPhotos != null &&
            DateTime.now().difference(latestPhotos).inDays < 4;
        final checkpoint =
            !photosRecent &&
            (next == null ||
                (next.day == 1 && (next.week - 1) % meta.weeksPerBlock == 0));
        return Scaffold(
          appBar: AppBar(
            title: InkWell(
              onTap: () => _pickProgram(context),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/icon/mark.png',
                      width: 40,
                      height: 40,
                      semanticLabel: 'Gymmy',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(meta.title),
                  const SizedBox(width: 4),
                  const Icon(Icons.expand_more, color: C.dust),
                ],
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) => _menu(context, prog, v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'switch', child: Text('Switch program')),
                  PopupMenuItem(
                    value: 'guide',
                    child: Text('How to read the program'),
                  ),
                  PopupMenuItem(
                    value: 'backup',
                    child: Text('Backup and restore'),
                  ),
                  PopupMenuItem(value: 'reset', child: Text('Reset program')),
                ],
              ),
            ],
          ),
          body: _HomeBody(
            pinned: current == null
                ? null
                : _PinnedWorkout(
                    prog: prog,
                    day: current,
                    onTap: () => _open(context, prog, current),
                  ),
            left: [
              // ---- Hero: where you are ----
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        next == null ? 'Done' : 'Week ${next.week}',
                        style: numeral(56),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 6),
                    child: Text(
                      next == null
                          ? 'all ${prog.weeks.length} weeks'
                          : 'of ${prog.weeks.length}',
                      style: numeral(24, color: C.dust, w: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '$done/${prog.totalDays}',
                      style: numeral(24, w: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _WaveBar(prog: prog),
              const SizedBox(height: 12),
              if (current != null)
                _NextWorkout(
                  key: _heroKey,
                  day: current,
                  started: current.key == prog.inProgress?.key,
                  onTap: () => _open(context, prog, current),
                )
              else
                Text(
                  'You finished the program. Take your final photos and compare them with week 1.',
                  style: tt.bodyLarge,
                ),

              const SizedBox(height: 8),
              _TodayShortcuts(
                store: store,
                photosDue: checkpoint,
                photosDueLabel: next == null
                    ? 'Final photos due'
                    : next.week == 1
                    ? 'Starting photos due'
                    : '${meta.blockName} ${prog.blockOf(next.week)} photos due',
                onWeight: () => goToTab(2),
                onPhotos: () => goToTab(4),
              ),
              const SizedBox(height: 8),
              _WeekSummary(store: store, progs: progs),

              SectionTitle('${meta.blockName} $wave'),
              Text(
                meta.focus[wave] ?? '',
                style: tt.bodyMedium?.copyWith(color: C.dust),
              ),
            ],
            // On a wide screen (unfolded iPhone Duo, tablet) these sit in a second column.
            right: [
              const SectionTitle('Main lifts'),
              _KeyLifts(prog: prog),

              SectionTitle(
                'Schedule',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PlateDot(C.green, size: 8),
                    const SizedBox(width: 4),
                    Text('done', style: tt.labelSmall),
                    const SizedBox(width: 10),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: C.red, width: 2),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text('next', style: tt.labelSmall),
                  ],
                ),
              ),
              _ScheduleGrid(
                prog: prog,
                next: next,
                onOpen: (d) => _open(context, prog, d),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// This week at a glance: workouts, average feel, weight change and week streak.
class _WeekSummary extends StatelessWidget {
  final AppStore store;
  final Programs progs;
  const _WeekSummary({required this.store, required this.progs});

  static DateTime _monday(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  int _workoutsIn(DateTime from, DateTime to) {
    var n = 0;
    for (final p in progs.all) {
      for (final l in p.logs.values) {
        if (l.completed == null) continue;
        final d = parseDay(l.completed!);
        if (!d.isBefore(from) && d.isBefore(to)) n++;
      }
    }
    store.workouts.forEach((k, v) {
      final d = parseDay(k);
      if (v.isNotEmpty && !d.isBefore(from) && d.isBefore(to)) n++;
    });
    return n;
  }

  double? _avgWeight(DateTime from, DateTime to) {
    final v = store.weights.entries
        .where(
          (e) =>
              !parseDay(e.key).isBefore(from) && parseDay(e.key).isBefore(to),
        )
        .map((e) => e.value)
        .toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  /// For each day of the week starting [start]: did you train, and how did it feel (rounded avg).
  List<({bool trained, int? feel})> _days(DateTime start) {
    final trained = <String>{};
    final feels = <String, List<int>>{};
    for (final p in progs.all) {
      for (final l in p.logs.values) {
        if (l.completed == null) continue;
        trained.add(l.completed!);
        if (l.feel != null)
          feels.putIfAbsent(l.completed!, () => []).add(l.feel!);
      }
    }
    store.workouts.forEach((k, v) {
      if (v.isNotEmpty) trained.add(k);
    });
    store.dayNotes.forEach((k, v) {
      if (v['f'] is int) feels.putIfAbsent(k, () => []).add(v['f'] as int);
    });
    return [
      for (var i = 0; i < 7; i++)
        () {
          final k = dayKey(start.add(Duration(days: i)));
          final f = feels[k];
          return (
            trained: trained.contains(k) || f != null,
            feel: f == null
                ? null
                : (f.reduce((a, b) => a + b) / f.length).round(),
          );
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    final start = _monday(now);
    final end = start.add(const Duration(days: 7));
    final prevStart = start.subtract(const Duration(days: 7));
    final todayIdx = now.weekday - 1;
    final week = _days(start);
    final workouts = _workoutsIn(start, end);
    final w = _avgWeight(start, end), wPrev = _avgWeight(prevStart, start);
    final change = w != null && wPrev != null ? w - wPrev : null;

    // Week streak: consecutive weeks with at least one workout (this week counts once it has one).
    var streak = 0;
    var ws = workouts > 0 ? start : prevStart;
    for (var i = 0; i < 104; i++) {
      if (_workoutsIn(ws, ws.add(const Duration(days: 7))) == 0) break;
      streak++;
      ws = ws.subtract(const Duration(days: 7));
    }

    // Compact inline stat: big number with its label beside it.
    Widget stat(String value, String label, {Color color = C.chalk}) =>
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: numeral(22, color: color), maxLines: 1),
              const SizedBox(width: 5),
              Flexible(child: Text(label, style: tt.labelSmall, maxLines: 2)),
            ],
          ),
        );

    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final fmt = DateFormat('d MMM');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('This week', style: tt.titleMedium),
              const Spacer(),
              Text(
                '${fmt.format(start)} – ${fmt.format(end.subtract(const Duration(days: 1)))}',
                style: tt.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Mon–Sun: training days show how they felt (or a tick), today has a red ring.
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    label:
                        '${names[i]}${week[i].trained ? ', trained' : ''}'
                        '${week[i].feel != null ? ', felt ${feelScale[week[i].feel! - 1].$2}' : ''}'
                        '${i == todayIdx ? ', today' : ''}',
                    child: Column(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: week[i].trained
                                ? C.steel
                                : Colors.transparent,
                            border: Border.all(
                              color: i == todayIdx
                                  ? C.red
                                  : (week[i].trained ? C.green : C.rim),
                              width: i == todayIdx ? 2.5 : 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: !week[i].trained
                              ? null
                              : week[i].feel != null
                              ? Text(
                                  feelEmoji(week[i].feel)!,
                                  style: const TextStyle(fontSize: 16),
                                )
                              : const Icon(
                                  Icons.check,
                                  color: C.green,
                                  size: 15,
                                ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          letters[i],
                          style: tt.labelSmall?.copyWith(
                            color: i == todayIdx ? C.chalk : C.dust,
                            fontWeight: i == todayIdx ? FontWeight.w600 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat('$workouts', workouts == 1 ? 'workout' : 'workouts'),
              stat(
                change == null
                    ? '–'
                    : '${change > 0
                          ? '+'
                          : change < 0
                          ? '−'
                          : ''}${change.abs().toStringAsFixed(1)}',
                change == null ? 'kg vs last wk' : 'kg vs last wk',
                color: change == null
                    ? C.chalk
                    : (change < 0
                          ? C.green
                          : change > 0
                          ? C.yellow
                          : C.chalk),
              ),
              stat(
                streak == 0 ? '–' : '$streak',
                streak == 1 ? 'week streak' : 'week streak',
                color: streak > 0 ? C.red : C.chalk,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One segment per week, grouped by wave/phase; each fills as that week's workouts are done.
class _WaveBar extends StatelessWidget {
  final ProgramStore prog;
  const _WaveBar({required this.prog});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var w = 0; w < prog.weeks.length; w++) ...[
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: C.steel,
                borderRadius: BorderRadius.circular(3),
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor:
                    prog.weeks[w].where(prog.isDone).length /
                    prog.weeks[w].length,
                child: Container(
                  decoration: BoxDecoration(
                    color: C.red,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          if (w < prog.weeks.length - 1)
            SizedBox(width: (w + 1) % prog.meta.weeksPerBlock == 0 ? 10 : 3),
        ],
      ],
    );
  }
}

final _heroKey = GlobalKey();

/// Items at the top of the Program home `left` list up to and including the
/// next-workout card (kept clear of a side camera column).
const _homeTopItems = 5;

/// Wide enough for two columns: an unfolded iPhone Duo or other foldable, a tablet.
const kWideLayout = 760.0;

/// Program home: one scrolling column on a phone; on a wide screen, where you are
/// (left) and lifts + schedule (right), each scrolling on its own.
class _HomeBody extends StatelessWidget {
  final Widget? pinned;
  final List<Widget> left, right;
  const _HomeBody({
    required this.pinned,
    required this.left,
    required this.right,
  });
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < kWideLayout) {
          return _PinOnScroll(
            anchor: _heroKey,
            pinned: pinned,
            list: (c) => ListView(
              controller: c,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                // The top of the page (week, hero) starts beside the clock on an
                // iPhone Duo front screen, so it stays clear of the column; the
                // rest may run under it (SideSafe flow).
                SideSafe(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: left.take(_homeTopItems).toList(),
                  ),
                ),
                ...left.skip(_homeTopItems),
                ...right,
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _PinOnScroll(
                anchor: _heroKey,
                pinned: pinned,
                list: (c) => ListView(
                  controller: c,
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 32),
                  children: left,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 20, 32),
                children: right,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Shows [pinned] over the top of the list once [anchor] has scrolled out of view.
class _PinOnScroll extends StatefulWidget {
  final GlobalKey anchor;
  final Widget? pinned;
  final Widget Function(ScrollController) list;
  const _PinOnScroll({
    required this.anchor,
    required this.pinned,
    required this.list,
  });
  @override
  State<_PinOnScroll> createState() => _PinOnScrollState();
}

class _PinOnScrollState extends State<_PinOnScroll> {
  final _c = ScrollController();
  bool _show = false;

  @override
  void initState() {
    super.initState();
    // Positions update on the next layout, so check after the frame.
    _c.addListener(
      () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _check();
      }),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _check() {
    final box = widget.anchor.currentContext?.findRenderObject() as RenderBox?;
    final me = context.findRenderObject() as RenderBox?;
    // Off-screen (not laid out) once scrolled far past it.
    final gone = box == null || !box.attached
        ? _c.hasClients && _c.offset > 200
        : box.localToGlobal(Offset.zero, ancestor: me).dy + box.size.height < 8;
    if (gone != _show) setState(() => _show = gone);
  }

  @override
  Widget build(BuildContext context) {
    final show = _show && widget.pinned != null;
    return Stack(
      children: [
        widget.list(_c),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !show,
            // Clip so the hidden bar can't show above the page (over the app bar).
            child: ClipRect(
              child: AnimatedSlide(
                offset: show ? Offset.zero : const Offset(0, -1.05),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: widget.pinned ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Slim red bar pinned at the top of the Program page: back into the workout.
class _PinnedWorkout extends StatelessWidget {
  final ProgramStore prog;
  final ProgDay day;
  final VoidCallback onTap;
  const _PinnedWorkout({
    required this.prog,
    required this.day,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final started = prog.logs[day.key]?.started;
    final sub = started == null
        ? 'Week ${day.week}, day ${day.day}'
        : '${fmtDuration((DateTime.now().millisecondsSinceEpoch - started) ~/ 1000)} so far';
    return SideSafe(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          12,
          6,
          12,
          10,
        ), // room for the shadow inside the clip
        child: Material(
          color: C.red,
          elevation: 6,
          shadowColor: Colors.black,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Row(
                children: [
                  Flexible(
                    flex: 3,
                    child: Text(
                      day.name,
                      style: numeral(24, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Text(
                      sub,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    started == null ? 'Start' : 'Continue',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: C.red,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NextWorkout extends StatelessWidget {
  final ProgDay day;
  final bool started;
  final VoidCallback onTap;
  const _NextWorkout({
    super.key,
    required this.day,
    required this.onTap,
    this.started = false,
  });
  @override
  Widget build(BuildContext context) {
    final exercises = day.groups.expand((g) => g.exercises).length;
    final mainLift = day.groups
        .where((g) => g.name.toLowerCase().startsWith('exercise'))
        .expand((g) => g.exercises)
        .map((e) => e.name)
        .firstOrNull;
    return Material(
      color: C.red,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      started
                          ? 'In progress, week ${day.week} day ${day.day}'
                          : 'Next workout, day ${day.day}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(day.name, style: numeral(36, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (mainLift != null) mainLift,
                        '$exercises exercises',
                      ].join(', '),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: C.red,
                  size: 32,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two slim shortcuts under the next workout: today's weigh-in and progress photos.
/// Each is highlighted when something is due, and jumps to its tab.
class _TodayShortcuts extends StatelessWidget {
  final AppStore store;
  final bool photosDue;
  final String photosDueLabel;
  final VoidCallback onWeight, onPhotos;
  const _TodayShortcuts({
    required this.store,
    required this.photosDue,
    required this.photosDueLabel,
    required this.onWeight,
    required this.onPhotos,
  });

  @override
  Widget build(BuildContext context) {
    final today = store.weights[dayKey(DateTime.now())];
    final latest = store.checkIns().isEmpty
        ? null
        : store.checkIns().first.date;
    final days = latest == null
        ? null
        : DateTime.now().difference(latest).inDays;
    final photoText = photosDue
        ? 'Check-in due'
        : days == null
        ? 'No photos yet'
        : days == 0
        ? 'Photos today'
        : 'Photos ${days}d ago';
    final row = Row(
      children: [
        Expanded(
          child: _Shortcut(
            icon: today == null
                ? Icons.monitor_weight_outlined
                : Icons.check_circle,
            iconColor: today == null ? C.yellow : C.green,
            text: today == null ? 'Log weight' : '${fmtKg(today)} kg today',
            due: today == null,
            dueColor: C.yellow,
            onTap: onWeight,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Tooltip(
            message: photosDue ? photosDueLabel : 'Progress photos',
            child: _Shortcut(
              icon: Icons.photo_camera_outlined,
              iconColor: photosDue ? C.green : C.dust,
              text: photoText,
              due: photosDue,
              dueColor: C.green,
              onTap: onPhotos,
            ),
          ),
        ),
      ],
    );
    if (today != null) return row;
    // Until today's weight is in, remind how to weigh in so the trend stays honest.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.wb_twilight, size: 14, color: C.yellow),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Weigh in each morning after you wake up: after the toilet, before food or water. '
                  'Same conditions every day keep the trend honest.',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(height: 1.35),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Slim solid shortcut: filled with [dueColor] when something is due, quiet grey otherwise.
class _Shortcut extends StatelessWidget {
  final IconData icon;
  final Color iconColor, dueColor;
  final String text;
  final bool due;
  final VoidCallback onTap;
  const _Shortcut({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.due,
    required this.dueColor,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    // Dark text on yellow, white on green, for contrast.
    final fg = !due ? C.dust : (dueColor == C.yellow ? C.floor : Colors.white);
    return Material(
      color: due ? dueColor : C.mat,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 17, color: due ? fg : iconColor),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: fg,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: fg.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyLifts extends StatelessWidget {
  final ProgramStore prog;
  const _KeyLifts({required this.prog});
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final tiles = <Widget>[];
    prog.meta.keyLifts.forEach((label, names) {
      final series = prog.topWeightByWeek(names);
      final logged = [
        for (final v in series)
          if (v != null) v,
      ];
      final best = logged.isEmpty ? null : logged.reduce(math.max);
      final diff = logged.length < 2 ? null : logged.last - logged.first;
      tiles.add(
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: C.mat,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: tt.labelMedium?.copyWith(color: C.dust)),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(best == null ? '--' : fmtKg(best), style: numeral(32)),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      'kg',
                      style: numeral(15, color: C.dust, w: FontWeight.w500),
                    ),
                  ),
                  const Spacer(),
                  if (diff != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '${diff >= 0 ? '+' : '−'}${fmtKg(diff.abs())}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: diff > 0 ? C.green : C.dust,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 26,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _Spark(series),
                ),
              ),
            ],
          ),
        ),
      );
    });
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 10),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 10),
            Expanded(child: tiles[3]),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Text(
            'Heaviest logged set each week, weeks 1–${prog.weeks.length}',
            style: tt.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _Spark extends CustomPainter {
  final List<double?> v;
  _Spark(this.v);
  @override
  void paint(Canvas canvas, Size s) {
    // 12 week ticks along the bottom.
    for (var i = 0; i < v.length; i++) {
      final x = i / (v.length - 1) * s.width;
      canvas.drawCircle(Offset(x, s.height - 1.5), 1.5, Paint()..color = C.rim);
    }
    final pts = [
      for (var i = 0; i < v.length; i++)
        if (v[i] != null) (i, v[i]!),
    ];
    if (pts.isEmpty) return;
    var lo = pts.map((p) => p.$2).reduce(math.min),
        hi = pts.map((p) => p.$2).reduce(math.max);
    if (hi - lo < 1) {
      lo -= 1;
      hi += 1;
    }
    Offset o((int, double) p) => Offset(
      p.$1 / (v.length - 1) * s.width,
      s.height - 6 - (p.$2 - lo) / (hi - lo) * (s.height - 10),
    );
    final path = Path()..moveTo(o(pts.first).dx, o(pts.first).dy);
    for (final p in pts.skip(1)) {
      path.lineTo(o(p).dx, o(p).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = C.red
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in pts) {
      canvas.drawCircle(o(p), 3, Paint()..color = C.red);
    }
  }

  @override
  bool shouldRepaint(covariant _Spark old) => true;
}

class _ScheduleGrid extends StatelessWidget {
  final ProgramStore prog;
  final ProgDay? next;
  final ValueChanged<ProgDay> onOpen;
  const _ScheduleGrid({
    required this.prog,
    required this.next,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final rows = <Widget>[];
    for (var w = 0; w < prog.weeks.length; w++) {
      final per = prog.meta.weeksPerBlock;
      if (w % per == 0) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(top: w == 0 ? 0 : 14, bottom: 6, left: 2),
            child: Text(
              '${prog.meta.blockName} ${w ~/ per + 1}, weeks ${w + 1}–${(w + per).clamp(1, prog.weeks.length)}',
              style: tt.labelMedium?.copyWith(color: C.dust),
            ),
          ),
        );
      }
      final doneCount = prog.weeks[w].where(prog.isDone).length;
      rows.add(
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: C.mat,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Week ${w + 1}', style: numeral(20, w: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    doneCount == prog.weeks[w].length
                        ? 'Complete'
                        : '$doneCount of ${prog.weeks[w].length} done',
                    style: tt.labelSmall?.copyWith(
                      color: doneCount == prog.weeks[w].length
                          ? C.green
                          : C.dust,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final d in prog.weeks[w]) ...[
                    Expanded(
                      child: _DayCell(
                        day: d,
                        done: prog.isDone(d),
                        isNext: next?.key == d.key,
                        feel: prog.logs[d.key]?.feel,
                        onTap: () => onOpen(d),
                      ),
                    ),
                    if (d.day < prog.weeks[w].length) const SizedBox(width: 6),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}

class _DayCell extends StatelessWidget {
  final ProgDay day;
  final bool done, isNext;
  final int? feel;
  final VoidCallback onTap;
  const _DayCell({
    required this.day,
    required this.done,
    required this.isNext,
    this.feel,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final fg = done ? Colors.white : (isNext ? C.chalk : C.dust);
    return Semantics(
      button: true,
      label:
          'Week ${day.week} day ${day.day}, ${day.name}${done
              ? ', done'
              : isNext
              ? ', next'
              : ''}',
      child: Material(
        color: done ? C.green : C.steel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: isNext
              ? const BorderSide(color: C.red, width: 2.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 66,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Day ${day.day}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: fg.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      day.name,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ),
                if (done && feelEmoji(feel) != null) ...[
                  const SizedBox(height: 1),
                  Text(feelEmoji(feel)!, style: const TextStyle(fontSize: 13)),
                ] else if (done) ...[
                  const SizedBox(height: 2),
                  const Icon(Icons.check, size: 14, color: Colors.white),
                ] else if (isNext) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Next',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: C.red,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showGuide(BuildContext context, [ProgramMeta? meta]) {
  final tt = Theme.of(context).textTheme;
  Widget item(Color c, String title, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 5), child: PlateDot(c)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tt.titleSmall),
              Text(text, style: tt.bodyMedium?.copyWith(color: C.dust)),
            ],
          ),
        ),
      ],
    ),
  );
  showModalBottomSheet(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How to read the program', style: tt.headlineSmall),
            const SizedBox(height: 16),
            item(
              C.green,
              'Conditioning and warm-up',
              'Get your heart rate up first, while you are fresh.',
            ),
            item(
              C.yellow,
              'Prehab and core',
              'Smaller stability and core work.',
            ),
            item(
              C.red,
              'Main lifts',
              'The big movements of the day. Start light and only add weight if your form holds.',
            ),
            item(
              C.blue,
              'Supersets and circuits',
              'Do one set of each exercise in order, take the listed rest, then repeat for the number of sets.',
            ),
            const Divider(height: 24),
            for (final (t, x) in (meta ?? programs.first).guide)
              item(C.chalk, t, x),
          ],
        ),
      ),
    ),
  );
}

/// ---------------- A single program workout ----------------

class ProgramDayPage extends StatelessWidget {
  final ProgramStore prog;
  final ProgDay day;
  final RestTimer timer;
  final AppStore? store;
  const ProgramDayPage({
    super.key,
    required this.prog,
    required this.day,
    required this.timer,
    this.store,
  });

  /// After the last workout of a wave/phase, remind about progress photos next morning.
  void _maybeRemindPhotos() {
    final next = prog.nextDay;
    if (next == null || next.week == 1 || next.day != 1) return;
    if ((next.week - 1) % prog.meta.weeksPerBlock != 0) return;
    final latest = store?.checkIns().isNotEmpty == true
        ? store!.checkIns().first.date
        : null;
    if (latest != null && DateTime.now().difference(latest).inDays < 3) return;
    final mins = store?.weighReminderMinutes ?? 7 * 60 + 30;
    final now = DateTime.now();
    final when = DateTime(
      now.year,
      now.month,
      now.day + 1,
    ).add(Duration(minutes: mins));
    RestNotifier.instance.schedulePhotoReminder(
      when,
      '${prog.meta.title} ${prog.meta.blockName} ${prog.blockOf(next.week)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Week ${day.week}, day ${day.day}',
                  style: tt.labelMedium?.copyWith(color: C.dust),
                ),
                Flexible(
                  child: _SessionClock(prog: prog, day: day),
                ),
              ],
            ),
            Text(day.name, style: numeral(32)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'How to read the program',
            onPressed: () => showGuide(context, prog.meta),
            icon: const Icon(Icons.help_outline),
          ),
        ],
      ),
      body: Column(
        children: [
          MiniRestBar(timer: timer),
          Expanded(
            child: SideSafe(
              flow: true,
              child: ListenableBuilder(
                listenable: prog,
                builder: (context, _) {
                  final done = prog.isDone(day);
                  final exercises = <Widget>[
                    for (var g = 0; g < day.groups.length; g++) ...[
                      _GroupHeader(group: day.groups[g]),
                      if (ProgramStore.isSupersetGroup(day.groups[g]))
                        _SupersetCard(
                          key: ValueKey('ss-${day.key}-$g'),
                          prog: prog,
                          day: day,
                          g: g,
                          members: [
                            for (
                              var e = 0;
                              e < day.groups[g].exercises.length;
                              e++
                            )
                              (e, false),
                          ],
                          timer: timer,
                          color: C.group(day.groups[g].name),
                        )
                      else
                        for (var e = 0; e < day.groups[g].exercises.length; e++)
                          if (prog.partnerAt(day, g, e) != null)
                            _SupersetCard(
                              key: ValueKey('ss-${day.key}-$g-$e'),
                              prog: prog,
                              day: day,
                              g: g,
                              members: [(e, false), (e, true)],
                              timer: timer,
                              color: C.group(day.groups[g].name),
                              added: true,
                            )
                          else
                            _ExerciseCard(
                              prog: prog,
                              day: day,
                              g: g,
                              e: e,
                              timer: timer,
                              color: C.group(day.groups[g].name),
                              canSuperset: !_compactGroup(day.groups[g].name),
                            ),
                    ],
                  ];
                  final footer = <Widget>[
                    FeelAndNotes(
                      key: ValueKey('notes-${day.key}'),
                      feel: prog.logs[day.key]?.feel,
                      note: prog.logs[day.key]?.note ?? '',
                      onFeel: (f) => prog.setFeel(day, f),
                      onNote: (n) => prog.setNote(day, n),
                    ),
                    const SizedBox(height: 20),
                    done
                        ? OutlinedButton.icon(
                            onPressed: () => prog.setCompleted(day, null),
                            icon: const Icon(
                              Icons.check_circle,
                              color: C.green,
                            ),
                            label: Text(
                              'Finished ${DateFormat('EEE d MMM').format(parseDay(prog.logs[day.key]!.completed!))}'
                              '${prog.logs[day.key]!.duration == null ? '' : ' in ${fmtDuration(prog.logs[day.key]!.duration!)}'}'
                              '. Tap to undo',
                            ),
                          )
                        : FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(56),
                            ),
                            onPressed: () {
                              prog.setCompleted(day, dayKey(DateTime.now()));
                              final secs = prog.logs[day.key]?.duration;
                              if (secs != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${day.name} done in ${fmtDuration(secs)}',
                                    ),
                                    duration: const Duration(seconds: 4),
                                  ),
                                );
                              }
                              _maybeRemindPhotos();
                              HapticFeedback.mediumImpact();
                              timer.stop();
                              Navigator.pop(context);
                            },
                            icon: const Icon(Icons.flag),
                            label: const Text('Finish workout'),
                          ),
                  ];
                  return LayoutBuilder(
                    builder: (context, box) {
                      if (box.maxWidth < kWideLayout) {
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          children: [
                            // first group starts beside the clock: keep it clear
                            SideSafe(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: exercises.take(2).toList(),
                              ),
                            ),
                            ...exercises.skip(2),
                            const SizedBox(height: 24),
                            ...footer,
                          ],
                        );
                      }
                      // Wide screen: exercises on the left; how it felt, notes and Finish
                      // stay in view on the right.
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(20, 8, 12, 32),
                              children: exercises,
                            ),
                          ),
                          SizedBox(
                            width: math.min(380, box.maxWidth * 0.4),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                24,
                                20,
                                32,
                              ),
                              children: footer,
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Session length next to the week/day: "23 min so far" from the first ticked set,
/// "took 52 min" once finished.
class _SessionClock extends StatefulWidget {
  final ProgramStore prog;
  final ProgDay day;
  const _SessionClock({required this.prog, required this.day});
  @override
  State<_SessionClock> createState() => _SessionClockState();
}

class _SessionClockState extends State<_SessionClock> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.prog,
      builder: (context, _) {
        final l = widget.prog.logs[widget.day.key];
        String? text;
        if (l?.completed != null) {
          if (l!.duration != null) text = 'took ${fmtDuration(l.duration!)}';
        } else if (l?.started != null) {
          text =
              '${fmtDuration((DateTime.now().millisecondsSinceEpoch - l!.started!) ~/ 1000)} so far';
        }
        if (text == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.schedule, size: 13, color: C.dust),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: C.dust),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final ProgGroup group;
  const _GroupHeader({required this.group});
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final c = C.group(group.name);
    final n = group.exercises.length;
    final how = group.name.toLowerCase().startsWith('superset')
        ? 'Alternate these $n, then rest'
        : group.name.toLowerCase().startsWith('circuit') ||
              group.name.startsWith('Prehab')
        ? (n > 1 ? 'Go through all $n in order, then rest' : null)
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlateDot(c, size: 12),
              const SizedBox(width: 8),
              Text(group.name, style: tt.titleLarge),
              if (how != null) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    how,
                    style: tt.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          if (group.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 20),
              child: Text(group.note, style: tt.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// Rest timer bar pinned to the bottom of a workout, always in view.
/// Slides up and turns red when a rest starts, green when it ends.
/// Rest bar: counting down, "rest over", or (when [showIdle]) quick-start chips.
/// Shown in the workout and, without the idle row, on the main tabs so rest
/// keeps showing after you go back.
class MiniRestBar extends StatelessWidget {
  final RestTimer timer;
  final bool showIdle;
  const MiniRestBar({super.key, required this.timer, this.showIdle = true});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) {
        final state = timer.running
            ? 'run'
            : timer.justFinished
            ? 'done'
            : 'idle';
        Widget child;
        if (timer.running) {
          final secs = (timer.remaining.inMilliseconds / 1000).ceil();
          final frac = timer.total == 0
              ? 0.0
              : timer.remaining.inMilliseconds / (timer.total * 1000);
          child = Container(
            key: const ValueKey('run'),
            color: const Color(0xFF3A1A1C),
            child: Stack(
              children: [
                // the red fill drains left to right as rest counts down
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: frac.clamp(0.0, 1.0),
                    child: Container(color: C.red.withValues(alpha: 0.55)),
                  ),
                ),
                SideSafe(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                    child: Row(
                      children: [
                        const Icon(Icons.timer, color: Colors.white, size: 26),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Resting',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
                              style: numeral(40, color: Colors.white),
                            ),
                          ],
                        ),
                        const Spacer(),
                        _BarButton(
                          label: '+15s',
                          onTap: () => timer.addTime(15),
                        ),
                        const SizedBox(width: 8),
                        _BarButton(label: 'Skip', onTap: timer.stop),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        } else if (timer.justFinished) {
          child = Material(
            key: const ValueKey('done'),
            color: C.green,
            child: InkWell(
              onTap: timer.stop,
              child: SideSafe(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: Colors.white,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Rest over. Start your next set',
                          style: numeral(26, color: Colors.white),
                        ),
                      ),
                      const Icon(Icons.close, color: Colors.white70, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else if (!showIdle) {
          child = const SizedBox(width: double.infinity);
        } else {
          child = Container(
            key: const ValueKey('idle'),
            color: C.mat,
            child: SideSafe(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rest starts when you tick a set. Or start one:',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                    for (final s in [60, 75, 90])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${s}s',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          onPressed: () => timer.start(s),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (w, anim) => SlideTransition(
            position: Tween(
              begin: const Offset(0, -1),
              end: Offset.zero,
            ).animate(anim),
            child: w,
          ),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          child: KeyedSubtree(key: ValueKey(state), child: child),
        );
      },
    );
  }
}

class _BarButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _BarButton({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.18),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
    ),
  );
}

bool _compactGroup(String groupName) {
  final n = groupName.toLowerCase();
  return n.startsWith('conditioning') ||
      n.startsWith('warm') ||
      n.startsWith('prehab') ||
      n.startsWith('core');
}

/// What's at a slot: the programmed exercise (after any swap) or an added superset partner.
class _Slot {
  final ProgExercise ex;
  final String name;
  final ({String name, SwapScope? scope, String original})?
  swap; // null for a partner
  final ({String name, SwapScope scope})? partnerInfo; // set for a partner
  final List<SetLog> sets;
  final ({ProgDay day, List<SetLog> sets})? prev;
  final String key; // for fillGen / autoFilled
  _Slot._(
    this.ex,
    this.name,
    this.swap,
    this.partnerInfo,
    this.sets,
    this.prev,
    this.key,
  );

  bool get isPartner => partnerInfo != null;

  factory _Slot.at(
    ProgramStore prog,
    ProgDay day,
    int g,
    int e, {
    bool partner = false,
  }) {
    final anchor = day.groups[g].exercises[e];
    if (partner) {
      final p = prog.partnerAt(day, g, e)!;
      return _Slot._(
        ProgExercise.partnerOf(anchor, p.name),
        p.name,
        null,
        p,
        prog.partnerSetsFor(day, g, e),
        prog.previous(p.name, day),
        '${day.key}.$g.$e.p',
      );
    }
    final cur = prog.exerciseAt(day, g, e);
    return _Slot._(
      anchor,
      cur.name,
      cur,
      null,
      prog.setsFor(day, g, e),
      prog.previous(cur.name, day),
      '${day.key}.$g.$e',
    );
  }

  double? kgHint(int i) {
    final p = prev;
    if (p == null) return null;
    final ps = p.sets;
    return (i < ps.length ? ps[i] : ps.last).kg;
  }

  double? get suggest => _progressionSuggestion(ex, prev?.sets, name: name);
}

/// After set [i] is edited, copy its weight (and reps, when the target matches)
/// into later sets that are still empty or were filled this way before.
void _carry(ProgramStore prog, _Slot slot, int i, {required bool kg}) {
  final sets = slot.sets;
  final auto = prog.autoFilled.putIfAbsent(slot.key, () => <String>{});
  auto.remove('${kg ? 'k' : 'r'}$i');
  final src = sets[i];
  for (var j = i + 1; j < sets.length; j++) {
    final t = sets[j];
    if (t.done) continue;
    if (kg) {
      if (t.kg == null || auto.contains('k$j')) {
        t.kg = src.kg;
        src.kg == null ? auto.remove('k$j') : auto.add('k$j');
      }
    } else if (slot.ex.targetFor(j) == slot.ex.targetFor(i)) {
      if (t.reps.isEmpty || auto.contains('r$j')) {
        t.reps = src.reps;
        src.reps.isEmpty ? auto.remove('r$j') : auto.add('r$j');
      }
    }
  }
}

class _ExerciseCard extends StatelessWidget {
  final ProgramStore prog;
  final ProgDay day;
  final int g, e;
  final RestTimer timer;
  final Color color;

  /// Show the added superset partner of this slot instead of the exercise itself.
  final bool partner;

  /// Inside a superset card: no card chrome and no set rows (the superset card shows rounds).
  final bool embedded;
  final String? label; // "A1", "A2" in a superset
  final String? restOverride;
  final bool canSuperset;
  const _ExerciseCard({
    required this.prog,
    required this.day,
    required this.g,
    required this.e,
    required this.timer,
    required this.color,
    this.partner = false,
    this.embedded = false,
    this.label,
    this.restOverride,
    this.canSuperset = false,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final slot = _Slot.at(prog, day, g, e, partner: partner);
    final ex = slot.ex;
    final swap = slot.swap;
    final sets = slot.sets;
    final prev = slot.prev;
    final exKey = slot.key;
    final suggest = slot.suggest;
    final showNudge =
        suggest != null &&
        sets.any((s) => s.kg == null) &&
        !sets.any((s) => s.kg != null && s.kg! >= suggest);
    final restText = restOverride ?? ex.rest;
    final rest = parseRest(restText);
    final allDone = sets.every((s) => s.done);
    final compact = _compactGroup(day.groups[g].name);

    Widget spec(String label, String value, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(right: 18, bottom: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 170),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: tt.labelSmall),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: value, style: tt.titleSmall),
                  if (trailing != null)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: trailing,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    Widget strip(
      IconData icon,
      String text,
      String action,
      VoidCallback onTap,
    ) => Container(
      margin: const EdgeInsets.only(top: 2, bottom: 4, right: 6),
      padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
      decoration: BoxDecoration(
        color: C.blue.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: C.blue),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: tt.labelMedium?.copyWith(color: C.chalk)),
          ),
          TextButton(
            onPressed: () {
              onTap();
              HapticFeedback.selectionClick();
            },
            child: Text(action, style: const TextStyle(color: C.blue)),
          ),
        ],
      ),
    );

    final children = <Widget>[
      Row(
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                label!,
                style: numeral(18, color: C.blue, w: FontWeight.w600),
              ),
            ),
          Expanded(
            child: Text(
              slot.name,
              style: tt.titleMedium?.copyWith(fontSize: 17),
            ),
          ),
          if (allDone && !embedded)
            const Padding(
              padding: EdgeInsets.only(right: 2),
              child: Icon(Icons.check_circle, color: C.green, size: 20),
            ),
          if (!slot.isPartner)
            TextButton.icon(
              onPressed: () async {
                final choice = await showSwapSheet(
                  context,
                  current: slot.name,
                  usedBefore: prog.usedSwapNames,
                  allowSuperset: canSuperset,
                );
                if (choice == null) return;
                if (choice.superset) {
                  prog.addPartner(
                    day,
                    g,
                    e,
                    choice.name,
                    restOfProgram: choice.restOfProgram,
                  );
                } else {
                  prog.swapExercise(
                    day,
                    g,
                    e,
                    choice.name,
                    restOfProgram: choice.restOfProgram,
                  );
                }
                HapticFeedback.selectionClick();
              },
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: C.dust,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Swap'),
            ),
        ],
      ),
      if (swap != null && swap.scope != null)
        strip(
          Icons.swap_horiz,
          'Swapped from ${swap.original}, '
              '${swap.scope == SwapScope.workout ? 'this workout only' : 'rest of program'}',
          'Undo',
          () => prog.undoSwap(day, g, e),
        ),
      if (slot.isPartner)
        strip(
          Icons.link,
          'Superset added, '
              '${slot.partnerInfo!.scope == SwapScope.workout ? 'this workout only' : 'rest of program'}',
          'Remove',
          () => prog.removePartner(day, g, e),
        ),
      // The program's notes describe the original exercise, so hide them once swapped.
      if (ex.notes.isNotEmpty && swap?.scope == null)
        Padding(
          padding: const EdgeInsets.only(top: 2, right: 6),
          child: Text(ex.notes, style: tt.bodySmall),
        ),
      const SizedBox(height: 10),
      Wrap(
        children: [
          spec('Sets', ex.sets.isEmpty ? '–' : ex.sets),
          spec('Reps', ex.repsLabel.isEmpty ? 'Your choice' : ex.repsLabel),
          if (ex.rpe.isNotEmpty) spec('RPE', ex.rpe),
          if (ex.tempo.isNotEmpty) spec('Tempo', ex.tempo),
          if (restText.isNotEmpty)
            GestureDetector(
              onTap: rest == null ? null : () => timer.start(rest),
              child: spec(
                'Rest',
                restText,
                trailing: rest == null
                    ? null
                    : const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.timer_outlined,
                          size: 16,
                          color: C.red,
                        ),
                      ),
              ),
            ),
        ],
      ),
      if (ex.wuSets.isNotEmpty || ex.wuReps.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'Warm-up first: ${ex.wuSets.isEmpty ? '' : '${ex.wuSets} × '}${ex.wuReps}',
            style: tt.bodySmall,
          ),
        ),
      if (prev != null)
        Container(
          margin: const EdgeInsets.only(bottom: 8, right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: C.steel,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.history, size: 15, color: C.dust),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Week ${prev.day.week}: ${prev.sets.map((s) => [if (s.kg != null) '${fmtKg(s.kg!)}kg', if (s.reps.isNotEmpty) s.reps].join(' × ')).join(',  ')}',
                  style: tt.labelMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      if (showNudge && !compact)
        Container(
          margin: const EdgeInsets.only(bottom: 8, right: 6),
          padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
          decoration: BoxDecoration(
            color: C.green.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up, size: 16, color: C.green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'You hit all your reps last time. Try ${fmtKg(suggest)} kg',
                  style: tt.labelMedium?.copyWith(color: C.chalk),
                ),
              ),
              TextButton(
                onPressed: () {
                  final auto = prog.autoFilled.putIfAbsent(
                    exKey,
                    () => <String>{},
                  );
                  for (var j = 0; j < sets.length; j++) {
                    if (sets[j].kg != null) continue;
                    sets[j].kg = suggest;
                    if (j > 0)
                      auto.add('k$j'); // follows set 1 if you change it
                  }
                  prog.fillGen[exKey] = (prog.fillGen[exKey] ?? 0) + 1;
                  HapticFeedback.selectionClick();
                  prog.save();
                },
                child: Text(
                  'Use ${fmtKg(suggest)} kg',
                  style: const TextStyle(color: C.green),
                ),
              ),
            ],
          ),
        ),
      if (!embedded && compact)
        _Rounds(
          sets: sets,
          onTap: (i) {
            sets[i].done = !sets[i].done;
            if (sets[i].done) {
              HapticFeedback.lightImpact();
              if (rest != null) timer.start(rest);
            }
            prog.save();
          },
        )
      else if (!embedded) ...[
        for (var i = 0; i < sets.length; i++)
          _swipeToRemove(
            key: ValueKey('swipe.$exKey.$i.${prog.fillGen[exKey] ?? 0}'),
            enabled: i >= ex.setCount,
            onRemove: () {
              sets.removeAt(i);
              prog.fillGen[exKey] = (prog.fillGen[exKey] ?? 0) + 1;
              prog.save();
            },
            child: _SetRow(
              key: ValueKey('$exKey.$i.${prog.fillGen[exKey] ?? 0}'),
              index: i,
              number: _setNumber(sets, i),
              log: sets[i],
              target: i < ex.setCount
                  ? ex.targetFor(i)
                  : ex.targetFor(ex.setCount - 1),
              kgHint: slot.kgHint(i),
              onChanged: prog.save,
              onEdited: (kg) => _carry(prog, slot, i, kg: kg),
              restSeconds: rest,
              restText: restText,
              onDone: () {
                if (rest != null) timer.start(rest);
              },
              onType: (t) {
                sets[i].type = t;
                prog.save();
              },
              // Only sets you added can be removed; the program's own sets stay.
              onRemove: i < ex.setCount
                  ? null
                  : () {
                      sets.removeAt(i);
                      prog.fillGen[exKey] = (prog.fillGen[exKey] ?? 0) + 1;
                      prog.save();
                    },
            ),
          ),
        _AddSetButton(
          label: 'Add set',
          nextNumber: '${sets.where((s) => s.type.isEmpty).length + 1}',
          onAddType: (type) {
            final last = sets.isEmpty ? null : sets.last;
            sets.add(SetLog(kg: last?.kg, reps: last?.reps ?? '', type: type));
            HapticFeedback.selectionClick();
            prog.save();
          },
          // Take away the last set you added (the program's own sets stay).
          removeLabel: 'Remove set',
          onRemove: sets.length <= ex.setCount
              ? null
              : () {
                  sets.removeLast();
                  prog.fillGen[exKey] = (prog.fillGen[exKey] ?? 0) + 1;
                  HapticFeedback.selectionClick();
                  prog.save();
                },
        ),
      ],
    ];

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
    if (embedded) return column;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: allDone ? C.green : color, width: 4),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      child: column,
    );
  }
}

/// Set number shown on the left: work sets count 1, 2, 3...; warm-up, drop and failure sets show W, D, F.
String _setNumber(List<SetLog> sets, int i) {
  final t = sets[i].type;
  if (t.isNotEmpty)
    return setTypes
        .firstWhere((x) => x.$1 == t, orElse: () => setTypes.first)
        .$3;
  return '${sets.take(i + 1).where((s) => s.type.isEmpty).length}';
}

Color _setTypeColor(String t) => switch (t) {
  'w' => C.yellow,
  'd' => C.blue,
  'f' => C.red,
  _ => C.dust,
};

/// Sets you added can be swiped away to the left.
Widget _swipeToRemove({
  required Key key,
  required bool enabled,
  required VoidCallback onRemove,
  required Widget child,
}) {
  if (!enabled) return KeyedSubtree(key: key, child: child);
  return Dismissible(
    key: key,
    direction: DismissDirection.endToStart,
    onDismissed: (_) => onRemove(),
    background: Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        color: C.red.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline, color: Colors.white),
          SizedBox(width: 6),
          Text(
            'Remove',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
    child: child,
  );
}

/// One row of the set-type menu: a coloured badge (number, W, D or F) and name.
PopupMenuItem<String> _setTypeItem(
  String key,
  String name,
  String letter,
  String workNumber, {
  bool bold = false,
}) => PopupMenuItem(
  value: key,
  child: Row(
    children: [
      Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: key.isEmpty
              ? C.steel
              : _setTypeColor(key).withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          key.isEmpty ? workNumber : letter,
          style: numeral(15, color: key.isEmpty ? C.chalk : _setTypeColor(key)),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        name,
        style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
    ],
  ),
);

/// "+ Add set" / "+ Add round" at the bottom left of a card.
class _AddSetButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap; // plain add (rounds)
  final ValueChanged<String>?
  onAddType; // add with a set type picked from a menu
  final String? nextNumber; // number the next work set would get, for the menu
  final String?
  removeLabel; // shown when there's an added set/round to take away
  final VoidCallback? onRemove;
  const _AddSetButton({
    required this.label,
    this.onTap,
    this.onAddType,
    this.nextNumber,
    this.removeLabel,
    this.onRemove,
  });

  Widget _look(BuildContext context, IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: C.dust),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(fontSize: 12, color: C.dust),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(6);
    final add = onAddType != null
        ? PopupMenuButton<String>(
            tooltip: 'Add a set',
            padding: EdgeInsets.zero,
            position: PopupMenuPosition.under,
            color: C.mat,
            onSelected: onAddType,
            itemBuilder: (context) => [
              for (final (key, name, letter) in setTypes)
                _setTypeItem(key, name, letter, nextNumber ?? ''),
            ],
            child: _look(context, Icons.add, label),
          )
        : InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: _look(context, Icons.add, label),
          );
    return Wrap(
      spacing: 6,
      children: [
        add,
        if (onRemove != null)
          InkWell(
            onTap: onRemove,
            borderRadius: radius,
            child: _look(context, Icons.remove, removeLabel ?? 'Remove'),
          ),
      ],
    );
  }
}

/// A superset or circuit in one card: each exercise's details, then rounds where
/// one tick covers a set of every exercise and starts one rest.
class _SupersetCard extends StatefulWidget {
  final ProgramStore prog;
  final ProgDay day;
  final int g;
  final List<(int, bool)> members; // (exercise index, is added partner)
  final RestTimer timer;
  final Color color;
  final bool added; // a superset the user added (vs one from the program)
  const _SupersetCard({
    super.key,
    required this.prog,
    required this.day,
    required this.g,
    required this.members,
    required this.timer,
    required this.color,
    this.added = false,
  });
  @override
  State<_SupersetCard> createState() => _SupersetCardState();
}

class _SupersetCardState extends State<_SupersetCard> {
  int? _flashRound;
  Timer? _flashTimer;

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final prog = widget.prog;
    final day = widget.day;
    final g = widget.g;
    final slots = [
      for (final (e, p) in widget.members)
        _Slot.at(prog, day, g, e, partner: p),
    ];
    final rounds = slots
        .map((s) => s.sets.length)
        .reduce((a, b) => a > b ? a : b);
    // Rest after a round: the last exercise's rest ("90s, then repeat the superset").
    int? rest;
    for (final s in slots.reversed) {
      rest = s.ex.restSeconds;
      if (rest != null) break;
    }
    final allDone = slots.every((s) => s.sets.every((x) => x.done));
    final letter = widget.added
        ? 'A'
        : (RegExp(r'\b([A-Z])$').firstMatch(day.groups[g].name)?.group(1) ??
              'A');
    final restLabel = rest == null
        ? null
        : '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}';

    bool roundDone(int r) =>
        slots.every((s) => r >= s.sets.length || s.sets[r].done);

    void toggle(int r) {
      final done = !roundDone(r);
      for (final s in slots) {
        if (r >= s.sets.length) continue;
        final log = s.sets[r];
        log.done = done;
        if (!done) continue;
        final target = s.ex.targetFor(r);
        if (log.reps.isEmpty && target.length <= 12) {
          log.reps = target;
          _carry(prog, s, r, kg: false);
        }
        final hint = s.kgHint(r);
        if (log.kg == null && hint != null) {
          log.kg = hint;
          _carry(prog, s, r, kg: true);
        }
      }
      if (done) {
        HapticFeedback.lightImpact();
        if (rest != null) widget.timer.start(rest);
        _flashTimer?.cancel();
        setState(() => _flashRound = r);
        _flashTimer = Timer(const Duration(milliseconds: 2800), () {
          if (mounted) setState(() => _flashRound = null);
        });
      }
      prog.save();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: C.mat,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          left: BorderSide(color: allDone ? C.green : C.blue, width: 4),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.link, size: 16, color: C.blue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Back to back, one tick per round${restLabel == null ? '' : ', then rest $restLabel'}',
                  style: tt.labelMedium?.copyWith(color: C.blue),
                ),
              ),
              if (allDone)
                const Icon(Icons.check_circle, color: C.green, size: 20),
              const SizedBox(width: 6),
            ],
          ),
          const SizedBox(height: 8),
          for (var k = 0; k < slots.length; k++) ...[
            if (k > 0) const Divider(height: 18, color: C.steel),
            _ExerciseCard(
              prog: prog,
              day: day,
              g: g,
              e: widget.members[k].$1,
              partner: widget.members[k].$2,
              timer: widget.timer,
              color: widget.color,
              embedded: true,
              label: '$letter${k + 1}',
              // An added superset: go straight from the first exercise to the second.
              restOverride: widget.added && k == 0
                  ? 'None, go straight to ${slots[1].name}'
                  : null,
              canSuperset: false,
            ),
          ],
          const Divider(height: 18, color: C.steel),
          for (var r = 0; r < rounds; r++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      '${r + 1}',
                      style: numeral(
                        22,
                        color: roundDone(r) ? C.green : C.dust,
                        w: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        for (var k = 0; k < slots.length; k++)
                          if (r < slots[k].sets.length)
                            _SetRow(
                              key: ValueKey(
                                '${slots[k].key}.$r.${prog.fillGen[slots[k].key] ?? 0}',
                              ),
                              index: r,
                              lead: '$letter${k + 1}',
                              showTick: false,
                              log: slots[k].sets[r],
                              target: slots[k].ex.targetFor(r),
                              kgHint: slots[k].kgHint(r),
                              onChanged: prog.save,
                              onEdited: (kg) =>
                                  _carry(prog, slots[k], r, kg: kg),
                              onDone: () {},
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _TickButton(
                    done: roundDone(r),
                    label: 'Round ${r + 1} done',
                    onTap: () => toggle(r),
                  ),
                ],
              ),
            ),
            if (_flashRound == r && rest != null)
              Padding(
                padding: const EdgeInsets.only(left: 26, bottom: 4),
                child: Text(
                  'Rest $restLabel started',
                  style: tt.labelMedium?.copyWith(color: C.red),
                ),
              ),
          ],
          _AddSetButton(
            label: 'Add round',
            removeLabel: 'Remove round',
            // Only rounds you added can be taken away.
            onRemove: rounds <= slots.map((s) => s.ex.setCount).reduce(math.max)
                ? null
                : () {
                    for (final s in slots) {
                      if (s.sets.length == rounds) s.sets.removeLast();
                      prog.fillGen[s.key] = (prog.fillGen[s.key] ?? 0) + 1;
                    }
                    HapticFeedback.selectionClick();
                    prog.save();
                  },
            onTap: () {
              for (final s in slots) {
                final last = s.sets.isEmpty ? null : s.sets.last;
                s.sets.add(SetLog(kg: last?.kg, reps: last?.reps ?? ''));
              }
              HapticFeedback.selectionClick();
              prog.save();
            },
          ),
        ],
      ),
    );
  }
}

class _TickButton extends StatelessWidget {
  final bool done;
  final String label;
  final VoidCallback onTap;
  const _TickButton({
    required this.done,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    checked: done,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 26,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: done ? C.green : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: done ? C.green : C.rim, width: 2),
        ),
        child: Icon(Icons.check, color: done ? Colors.white : C.dust),
      ),
    ),
  );
}

/// If every set last time reached the top of the rep target, suggest a small jump in weight.
double? _progressionSuggestion(
  ProgExercise ex,
  List<SetLog>? prev, {
  String? name,
}) {
  // Only work sets count (not warm-up, drop or failure sets).
  prev = prev?.where((s) => s.type.isEmpty).toList();
  if (prev == null || prev.isEmpty || prev.length < ex.setCount) return null;
  double best = 0;
  for (var j = 0; j < prev.length; j++) {
    final s = prev[j];
    if (s.kg == null || s.kg! <= 0) return null;
    final target = ex.targetFor(j).toLowerCase();
    if (target.contains('sec') || target.contains('min')) return null;
    final nums = RegExp(r'\d+')
        .allMatches(target)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    if (nums.isEmpty) return null;
    final top = nums.reduce((a, b) => a > b ? a : b);
    final done = int.tryParse(
      RegExp(r'\d+').firstMatch(s.reps)?.group(0) ?? '',
    );
    if (done == null || done < top) return null;
    if (s.kg! > best) best = s.kg!;
  }
  final n = (name ?? ex.name).toLowerCase();
  final step = (n.contains('dumbbell') || n.contains('kettlebell')) ? 2.0 : 2.5;
  return best + step;
}

class _SetRow extends StatefulWidget {
  final int index;
  final SetLog log;
  final String target;
  final double? kgHint;
  final int? restSeconds;
  final String restText;
  final VoidCallback onChanged, onDone;
  final void Function(bool kg)? onEdited; // a field was edited by the user
  final bool showTick; // false in a superset round (one tick for the round)
  final String? lead; // shown instead of the set number ("A1")
  final String? number; // "1", "2", "W", "D"... (defaults to index + 1)
  final ValueChanged<String>?
  onType; // set type chosen from the set-number menu
  final VoidCallback? onRemove; // only for sets you added
  const _SetRow({
    this.number,
    this.onType,
    this.onRemove,
    this.onEdited,
    this.showTick = true,
    this.lead,
    super.key,
    required this.index,
    required this.log,
    required this.target,
    this.kgHint,
    this.restSeconds,
    this.restText = '',
    required this.onChanged,
    required this.onDone,
  });
  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  /// Tap the set number to mark it as a warm-up, drop or failure set (or remove a set you added).
  Widget _setNumberMenu(SetLog log) {
    final typed = log.type.isNotEmpty;
    final label = widget.number ?? '${widget.index + 1}';
    return SizedBox(
      width: 34,
      child: PopupMenuButton<String>(
        tooltip: 'Set type',
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        color: C.mat,
        onSelected: (v) {
          if (v == 'remove') {
            widget.onRemove?.call();
          } else {
            widget.onType?.call(v);
          }
        },
        itemBuilder: (context) => [
          for (final (key, name, letter) in setTypes)
            _setTypeItem(
              key,
              name,
              letter,
              '${widget.index + 1}',
              bold: log.type == key,
            ),
          if (widget.onRemove != null) ...[
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'remove',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, size: 22, color: C.red),
                  SizedBox(width: 12),
                  Text('Remove set', style: TextStyle(color: C.red)),
                ],
              ),
            ),
          ],
        ],
        child: Container(
          height: 30,
          alignment: Alignment.centerLeft,
          child: typed
              ? Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _setTypeColor(log.type).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    label,
                    style: numeral(16, color: _setTypeColor(log.type)),
                  ),
                )
              : Text(
                  label,
                  style: numeral(
                    20,
                    color: log.done ? C.green : C.dust,
                    w: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  late final _kg = TextEditingController(
    text: widget.log.kg == null ? '' : fmtKg(widget.log.kg!),
  );
  late final _reps = TextEditingController(text: widget.log.reps);
  final _kgFocus = FocusNode(), _repsFocus = FocusNode();

  /// Pick up values copied in from an earlier set (unless the field is being typed in).
  @override
  void didUpdateWidget(covariant _SetRow old) {
    super.didUpdateWidget(old);
    final log = widget.log;
    final kgText = log.kg == null ? '' : fmtKg(log.kg!);
    if (!_kgFocus.hasFocus &&
        double.tryParse(_kg.text.replaceAll(',', '.')) != log.kg) {
      _kg.text = kgText;
    }
    if (!_repsFocus.hasFocus && _reps.text.trim() != log.reps) {
      _reps.text = log.reps;
    }
  }

  String? _flash; // short confirmation shown under the row after ticking
  Timer? _flashTimer;

  @override
  void dispose() {
    _flashTimer?.cancel();
    _kg.dispose();
    _reps.dispose();
    _kgFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  void _showFlash() {
    final r = widget.restSeconds;
    final msg = r != null
        ? 'Rest ${r ~/ 60}:${(r % 60).toString().padLeft(2, '0')} started'
        : widget.restText.toLowerCase().startsWith('none')
        ? 'No rest: go to the next exercise'
        : null;
    if (msg == null) return;
    _flashTimer?.cancel();
    setState(() => _flash = msg);
    _flashTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  void _toggle() {
    final log = widget.log;
    final short = widget.target.length <= 12;
    setState(() => log.done = !log.done);
    if (log.done) {
      if (log.reps.isEmpty && short) {
        log.reps = widget.target;
        _reps.text = widget.target;
        widget.onEdited?.call(false);
      }
      if (log.kg == null && widget.kgHint != null) {
        log.kg = widget.kgHint;
        _kg.text = fmtKg(widget.kgHint!);
        widget.onEdited?.call(true);
      }
      HapticFeedback.lightImpact();
      KeyboardDone.release();
      widget.onDone();
      _showFlash();
    } else {
      _flashTimer?.cancel();
      _flash = null;
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final short = widget.target.length <= 12;
    final fieldStyle = numeral(20, w: FontWeight.w600);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (widget.lead == null && widget.onType != null)
            _setNumberMenu(log)
          else
            SizedBox(
              width: widget.lead == null ? 30 : 28,
              child: Text(
                widget.lead ?? widget.number ?? '${widget.index + 1}',
                style: widget.lead == null
                    ? numeral(
                        20,
                        color: log.done ? C.green : C.dust,
                        w: FontWeight.w600,
                      )
                    : numeral(15, color: C.blue, w: FontWeight.w600),
              ),
            ),
          SizedBox(
            width: 86,
            child: TextField(
              controller: _kg,
              focusNode: _kgFocus,
              style: fieldStyle,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                suffixText: 'kg',
                hintText: widget.kgHint == null ? '–' : fmtKg(widget.kgHint!),
                hintStyle: numeral(
                  20,
                  color: C.dust.withValues(alpha: 0.6),
                  w: FontWeight.w500,
                ),
              ),
              onChanged: (v) {
                log.kg = double.tryParse(v.replaceAll(',', '.'));
                widget.onEdited?.call(true);
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _reps,
              focusNode: _repsFocus,
              style: fieldStyle,
              decoration: InputDecoration(
                hintText: short ? widget.target : 'reps',
                hintStyle: numeral(
                  20,
                  color: C.dust.withValues(alpha: 0.6),
                  w: FontWeight.w500,
                ),
                suffixText: 'reps',
              ),
              onChanged: (v) {
                log.reps = v.trim();
                widget.onEdited?.call(false);
                widget.onChanged();
              },
            ),
          ),
          if (widget.showTick) const SizedBox(width: 8),
          if (widget.showTick)
            Semantics(
              button: true,
              checked: log.done,
              label: 'Set ${widget.index + 1} done',
              child: InkResponse(
                onTap: _toggle,
                radius: 26,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: log.done ? C.green : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: log.done ? C.green : C.rim,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.check,
                    color: log.done ? Colors.white : C.dust,
                    size: 22,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _flash == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(left: 30, bottom: 6),
                  child: Row(
                    children: [
                      Icon(
                        widget.restSeconds != null
                            ? Icons.timer
                            : Icons.arrow_downward,
                        size: 15,
                        color: C.green,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _flash!,
                        style: const TextStyle(
                          color: C.green,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Tappable round markers for conditioning / prehab work (no weight to log).
class _Rounds extends StatelessWidget {
  final List<SetLog> sets;
  final ValueChanged<int> onTap;
  const _Rounds({required this.sets, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final done = sets.where((s) => s.done).length;
    return Padding(
      padding: const EdgeInsets.only(top: 2, right: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < sets.length; i++)
                Semantics(
                  button: true,
                  checked: sets[i].done,
                  label: 'Round ${i + 1}',
                  child: InkResponse(
                    onTap: () => onTap(i),
                    radius: 24,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sets[i].done ? C.green : Colors.transparent,
                        border: Border.all(
                          color: sets[i].done ? C.green : C.rim,
                          width: 2,
                        ),
                      ),
                      child: sets[i].done
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 20,
                            )
                          : Text(
                              '${i + 1}',
                              style: numeral(
                                18,
                                color: C.dust,
                                w: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$done of ${sets.length} rounds done. Tap a round when you finish it.',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
