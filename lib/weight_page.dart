import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import 'store.dart';
import 'theme.dart';

typedef Pt = ({DateTime date, double kg, double trend});

/// Each entry plus its 7-day rolling average ("trend").
List<Pt> withTrend(List<MapEntry<DateTime, double>> s) {
  final out = <Pt>[];
  for (var i = 0; i < s.length; i++) {
    final from = s[i].key.subtract(const Duration(days: 6));
    final win = s
        .sublist(0, i + 1)
        .where((e) => !e.key.isBefore(from))
        .map((e) => e.value);
    out.add((
      date: s[i].key,
      kg: s[i].value,
      trend: win.reduce((a, b) => a + b) / win.length,
    ));
  }
  return out;
}

class WeightPage extends StatefulWidget {
  final AppStore store;
  const WeightPage({super.key, required this.store});
  @override
  State<WeightPage> createState() => _WeightPageState();
}

class _WeightPageState extends State<WeightPage> {
  final _c = TextEditingController();
  int _range = 30; // days; 0 = all
  AppStore get store => widget.store;

  double? _parse(String s) {
    final v = double.tryParse(s.replaceAll(',', '.'));
    return v != null && v > 0 ? v : null;
  }

  void _save() {
    final v = _parse(_c.text);
    if (v == null) return;
    store.setWeight(dayKey(DateTime.now()), v);
    HapticFeedback.lightImpact();
    _c.clear();
    FocusScope.of(context).unfocus();
  }

  Future<double?> _askKg(
    String title,
    double? initial, {
    String? deleteLabel,
    VoidCallback? onDelete,
  }) {
    final c = TextEditingController(
      text: initial == null ? '' : fmtKg(initial),
    );
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          style: numeral(36),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: 'kg'),
        ),
        actions: [
          if (onDelete != null)
            TextButton(
              onPressed: () {
                onDelete();
                Navigator.pop(ctx);
              },
              child: Text(deleteLabel ?? 'Delete'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _parse(c.text)),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(String day, double current) async {
    final v = await _askKg(
      DateFormat('EEEE d MMM').format(parseDay(day)),
      current,
      onDelete: () => store.removeWeight(day),
    );
    if (v != null) store.setWeight(day, v);
  }

  void _reminderSheet() {
    showModalBottomSheet(
      useSafeArea: true,
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListenableBuilder(
        listenable: store,
        builder: (ctx, _) {
          final tt = Theme.of(ctx).textTheme;
          final m = store.weighReminderMinutes;
          final time = TimeOfDay(hour: m ~/ 60, minute: m % 60);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Morning weigh-in reminder', style: tt.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    'A notification each morning to weigh in before eating or drinking. '
                    'It skips days you have already logged.',
                    style: tt.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Remind me'),
                    value: store.weighReminderOn,
                    activeThumbColor: C.yellow,
                    onChanged: (v) => store.setWeighReminder(on: v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: store.weighReminderOn,
                    title: const Text('Time'),
                    trailing: Text(
                      time.format(ctx),
                      style: numeral(24, w: FontWeight.w600),
                    ),
                    onTap: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: time,
                      );
                      if (t != null)
                        store.setWeighReminder(
                          on: true,
                          minutes: t.hour * 60 + t.minute,
                        );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _goal() async {
    final v = await _askKg(
      'Goal weight',
      store.goalWeight,
      deleteLabel: 'Remove goal',
      onDelete: store.goalWeight == null ? null : () => store.setGoal(null),
    );
    if (v != null) store.setGoal(v);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Body weight'),
        actions: [
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => IconButton(
              tooltip: 'Morning reminder',
              onPressed: _reminderSheet,
              icon: Icon(
                store.weighReminderOn
                    ? Icons.notifications_active
                    : Icons.notifications_none,
                color: store.weighReminderOn ? C.yellow : null,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _goal,
            icon: const Icon(Icons.flag_outlined, size: 18, color: C.green),
            label: Text(
              store.goalWeight == null
                  ? 'Set goal'
                  : 'Goal ${fmtKg(store.goalWeight!)}',
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final all = withTrend(store.weightSeries);
          final todayKey = dayKey(DateTime.now());
          final today = store.weights[todayKey];
          final latest = all.isEmpty ? null : all.last;
          final weekAgo = all.lastWhereOrNull(
            (p) => !p.date.isAfter(
              DateTime.now().subtract(const Duration(days: 7)),
            ),
          );
          final change = latest != null && weekAgo != null
              ? latest.trend - weekAgo.trend
              : null;
          final cutoff = _range == 0
              ? null
              : DateTime.now().subtract(Duration(days: _range));
          final shown = cutoff == null
              ? all
              : all.where((p) => p.date.isAfter(cutoff)).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              // ---- Hero: latest weight + trend ----
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      latest == null ? '--' : fmtKg(latest.kg),
                      style: numeral(72),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Text(
                        'kg',
                        style: numeral(24, color: C.dust, w: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    if (latest != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _Stat(
                            '7-day trend',
                            '${latest.trend.toStringAsFixed(1)} kg',
                          ),
                          const SizedBox(height: 8),
                          if (change != null)
                            _Stat(
                              'This week',
                              '${change > 0
                                  ? '+'
                                  : change < 0
                                  ? '−'
                                  : ''}${change.abs().toStringAsFixed(1)} kg',
                              color: change < 0
                                  ? C.green
                                  : change > 0
                                  ? C.yellow
                                  : C.chalk,
                            )
                          else if (store.goalWeight != null)
                            _Stat(
                              'To goal',
                              '${(latest.kg - store.goalWeight!).abs().toStringAsFixed(1)} kg',
                              color: C.green,
                            ),
                        ],
                      ),
                  ],
                ),
              ),

              // ---- Today's weigh-in ----
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: C.mat,
                  borderRadius: BorderRadius.circular(16),
                  border: Border(left: BorderSide(color: C.yellow, width: 4)),
                ),
                child: today != null
                    ? Row(
                        children: [
                          const Icon(Icons.check_circle, color: C.green),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Today's weigh-in: ${fmtKg(today)} kg",
                              style: tt.titleMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _edit(todayKey, today),
                            child: const Text('Edit'),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.wb_twilight,
                                color: C.yellow,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Weigh in right after you wake up',
                                style: tt.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'After the toilet, before food or water, in similar clothing. Same conditions each day keeps the trend honest.',
                            style: tt.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _c,
                                  style: numeral(26, w: FontWeight.w600),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.,]'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    hintText: '0.0',
                                    suffixText: 'kg',
                                  ),
                                  onSubmitted: (_) => _save(),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilledButton(
                                onPressed: _save,
                                child: const Text('Log weight'),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),

              // ---- Graph ----
              SectionTitle(
                'Trend',
                trailing: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 30, label: Text('1M')),
                    ButtonSegment(value: 90, label: Text('3M')),
                    ButtonSegment(value: 0, label: Text('All')),
                  ],
                  selected: {_range},
                  onSelectionChanged: (s) => setState(() => _range = s.first),
                ),
              ),
              Container(
                height: 260,
                padding: const EdgeInsets.fromLTRB(4, 16, 12, 8),
                decoration: BoxDecoration(
                  color: C.mat,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: shown.length < 2
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            all.length < 2
                                ? 'Log at least two mornings to see your graph.'
                                : 'Not enough entries in this range. Try All.',
                            textAlign: TextAlign.center,
                            style: tt.bodyMedium?.copyWith(color: C.dust),
                          ),
                        ),
                      )
                    : WeightChart(points: shown, goal: store.goalWeight),
              ),
              if (shown.length >= 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      _Legend(
                        const PlateDot(C.dust, size: 8),
                        'Daily weigh-in',
                      ),
                      _Legend(
                        Container(width: 18, height: 3, color: C.yellow),
                        '7-day trend',
                      ),
                      if (store.goalWeight != null)
                        _Legend(
                          Container(width: 18, height: 2, color: C.green),
                          'Goal',
                        ),
                      Text(
                        'Drag across the graph to read a day',
                        style: tt.labelSmall,
                      ),
                    ],
                  ),
                ),

              // ---- History ----
              if (all.isNotEmpty) const SectionTitle('History'),
              for (var i = all.length - 1; i >= 0; i--)
                _HistoryRow(
                  p: all[i],
                  prev: i > 0 ? all[i - 1].kg : null,
                  onTap: () => _edit(dayKey(all[i].date), all[i].kg),
                ),
            ],
          );
        },
      ),
    );
  }
}

extension<T> on List<T> {
  T? lastWhereOrNull(bool Function(T) f) {
    for (var i = length - 1; i >= 0; i--) {
      if (f(this[i])) return this[i];
    }
    return null;
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _Stat(this.label, this.value, {this.color = C.chalk});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        value,
        style: numeral(22, color: color, w: FontWeight.w600),
      ),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class _Legend extends StatelessWidget {
  final Widget mark;
  final String label;
  const _Legend(this.mark, this.label);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      mark,
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

class _HistoryRow extends StatelessWidget {
  final Pt p;
  final double? prev;
  final VoidCallback onTap;
  const _HistoryRow({required this.p, required this.prev, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final d = prev == null ? null : p.kg - prev!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('EEE d MMM yyyy').format(p.date),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (d != null && d != 0)
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(
                  '${d > 0 ? '+' : '−'}${d.abs().toStringAsFixed(1)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: d < 0 ? C.green : C.dust,
                  ),
                ),
              ),
            Text('${fmtKg(p.kg)} kg', style: numeral(20, w: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Interactive weight graph: daily dots, 7-day trend line, optional goal line,
/// drag/tap to scrub and read a day's values.
class WeightChart extends StatefulWidget {
  final List<Pt> points;
  final double? goal;
  const WeightChart({super.key, required this.points, this.goal});
  @override
  State<WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<WeightChart> {
  int? _sel;

  void _pick(Offset local, Size size) {
    final pts = widget.points;
    final geo = _Geo(pts, widget.goal, size);
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < pts.length; i++) {
      final d = (geo.x(pts[i].date) - local.dx).abs();
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    if (best != _sel) HapticFeedback.selectionClick();
    setState(() => _sel = best);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, size),
          onHorizontalDragStart: (d) => _pick(d.localPosition, size),
          onHorizontalDragUpdate: (d) => _pick(d.localPosition, size),
          onHorizontalDragEnd: (_) {},
          child: CustomPaint(
            size: size,
            painter: _ChartPainter(
              widget.points,
              widget.goal,
              _sel != null && _sel! < widget.points.length ? _sel : null,
            ),
          ),
        );
      },
    );
  }
}

class _Geo {
  static const left = 38.0, bottom = 22.0, top = 8.0;
  final List<Pt> pts;
  final Size size;
  late double lo, hi, t0, t1;
  _Geo(this.pts, double? goal, this.size) {
    final vals = [
      for (final p in pts) ...[p.kg, p.trend],
      if (goal != null) goal,
    ];
    lo = vals.reduce(math.min);
    hi = vals.reduce(math.max);
    final pad = math.max((hi - lo) * 0.12, 0.5);
    lo = (lo - pad).floorToDouble();
    hi = (hi + pad).ceilToDouble();
    t0 = pts.first.date.millisecondsSinceEpoch.toDouble();
    t1 = math.max(pts.last.date.millisecondsSinceEpoch.toDouble(), t0 + 1);
  }
  double get w => size.width - left;
  double get h => size.height - bottom - top;
  double x(DateTime d) =>
      left + (d.millisecondsSinceEpoch - t0) / (t1 - t0) * (w - 8) + 4;
  double y(double v) => top + h - (v - lo) / (hi - lo) * h;
}

class _ChartPainter extends CustomPainter {
  final List<Pt> pts;
  final double? goal;
  final int? sel;
  _ChartPainter(this.pts, this.goal, this.sel);

  void _text(
    Canvas c,
    String s,
    Offset at, {
    Color color = C.dust,
    double size = 11,
    bool bold = false,
    TextAlign align = TextAlign.left,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: body,
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    if (align == TextAlign.right) dx -= tp.width;
    if (align == TextAlign.center) dx -= tp.width / 2;
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = _Geo(pts, goal, size);

    // Horizontal grid with whole-kg labels.
    final grid = Paint()
      ..color = C.rim.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final span = g.hi - g.lo;
    final step = span <= 4
        ? 1.0
        : span <= 10
        ? 2.0
        : span <= 25
        ? 5.0
        : 10.0;
    for (var v = (g.lo / step).ceil() * step; v <= g.hi; v += step) {
      canvas.drawLine(
        Offset(_Geo.left, g.y(v)),
        Offset(size.width, g.y(v)),
        grid,
      );
      _text(
        canvas,
        fmtKg(v),
        Offset(_Geo.left - 8, g.y(v)),
        align: TextAlign.right,
      );
    }

    // Date labels: first, middle, last.
    final fmt = DateFormat('d MMM');
    final dateY = size.height - _Geo.bottom / 2 + 2;
    _text(canvas, fmt.format(pts.first.date), Offset(_Geo.left, dateY));
    if (pts.length > 4) {
      final mid = pts[pts.length ~/ 2];
      _text(
        canvas,
        fmt.format(mid.date),
        Offset(g.x(mid.date), dateY),
        align: TextAlign.center,
      );
    }
    _text(
      canvas,
      fmt.format(pts.last.date),
      Offset(size.width, dateY),
      align: TextAlign.right,
    );

    // Goal line.
    if (goal != null) {
      final gp = Paint()
        ..color = C.green
        ..strokeWidth = 1.5;
      final y = g.y(goal!);
      for (var x = _Geo.left; x < size.width; x += 10) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 6, size.width), y),
          gp,
        );
      }
    }

    // Trend area + line.
    final line = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = Offset(g.x(pts[i].date), g.y(pts[i].trend));
      i == 0 ? line.moveTo(o.dx, o.dy) : line.lineTo(o.dx, o.dy);
    }
    final area = Path.from(line)
      ..lineTo(g.x(pts.last.date), _Geo.top + g.h)
      ..lineTo(g.x(pts.first.date), _Geo.top + g.h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            C.yellow.withValues(alpha: 0.18),
            C.yellow.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, _Geo.top, size.width, g.h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = C.yellow
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Daily dots.
    final dot = Paint()..color = C.dust;
    final r = pts.length > 60 ? 2.0 : 3.2;
    for (final p in pts) {
      canvas.drawCircle(Offset(g.x(p.date), g.y(p.kg)), r, dot);
    }

    // Scrub marker + tooltip.
    if (sel != null) {
      final p = pts[sel!];
      final x = g.x(p.date);
      canvas.drawLine(
        Offset(x, _Geo.top),
        Offset(x, _Geo.top + g.h),
        Paint()
          ..color = C.chalk.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(Offset(x, g.y(p.kg)), 6, Paint()..color = C.chalk);
      canvas.drawCircle(
        Offset(x, g.y(p.trend)),
        4.5,
        Paint()..color = C.yellow,
      );

      const bw = 128.0, bh = 50.0;
      final bx = (x + 10 + bw > size.width) ? x - 10 - bw : x + 10;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, _Geo.top, bw, bh),
        const Radius.circular(10),
      );
      canvas.drawRRect(rect, Paint()..color = C.steel);
      _text(
        canvas,
        DateFormat('EEE d MMM').format(p.date),
        Offset(bx + 10, _Geo.top + 13),
      );
      _text(
        canvas,
        '${fmtKg(p.kg)} kg',
        Offset(bx + 10, _Geo.top + 33),
        color: C.chalk,
        size: 15,
        bold: true,
      );
      _text(
        canvas,
        'trend ${p.trend.toStringAsFixed(1)}',
        Offset(bx + bw - 10, _Geo.top + 34),
        color: C.yellow,
        align: TextAlign.right,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter o) =>
      o.pts != pts || o.goal != goal || o.sel != sel;
}
