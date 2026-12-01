import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'notifications.dart';
import 'store.dart';
import 'theme.dart';

/// Rest timer between sets. Uses a wall-clock end time so it stays accurate
/// even if frames are skipped. Keeps the screen awake while counting down.
class RestTimer extends ChangeNotifier with WidgetsBindingObserver {
  RestTimer() {
    WidgetsBinding.instance.addObserver(this);
  }

  /// While the app is in the background, let the phone notify you when rest ends.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_end != null) RestNotifier.instance.scheduleRestOver(_end!);
    } else if (state == AppLifecycleState.resumed) {
      RestNotifier.instance.cancel();
      // Rest ended while you were away: you already got the notification, so no second buzz.
      if (_end != null && remaining == Duration.zero) {
        _finish(alert: false);
      } else {
        notifyListeners();
      }
    }
  }

  DateTime? _end;
  int _total = 0;
  Timer? _ticker;
  Timer? _clearDone;
  bool justFinished = false;

  bool get running => _end != null;
  int get total => _total;
  Duration get remaining {
    if (_end == null) return Duration.zero;
    final r = _end!.difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  void start(int seconds) {
    _total = seconds;
    _end = DateTime.now().add(Duration(seconds: seconds));
    justFinished = false;
    _clearDone?.cancel();
    HapticFeedback.mediumImpact();
    RestNotifier.instance.ensurePermission();
    WakelockPlus.enable().catchError((_) {});
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    notifyListeners();
  }

  void addTime(int seconds) {
    if (_end == null) return;
    _end = _end!.add(Duration(seconds: seconds));
    _total += seconds;
    notifyListeners();
  }

  void stop() {
    _ticker?.cancel();
    _clearDone?.cancel();
    _end = null;
    justFinished = false;
    WakelockPlus.disable().catchError((_) {});
    notifyListeners();
  }

  void _tick() {
    if (_end != null && remaining == Duration.zero) {
      _finish();
      return;
    }
    notifyListeners();
  }

  void _finish({bool alert = true}) {
    {
      _ticker?.cancel();
      _end = null;
      justFinished = true;
      WakelockPlus.disable().catchError((_) {});
      if (alert) _alert();
      // Show "rest over" briefly, then go back to the quiet idle state by itself.
      _clearDone?.cancel();
      _clearDone = Timer(const Duration(seconds: 6), () {
        justFinished = false;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> _alert() async {
    SystemSound.play(SystemSoundType.alert);
    for (var i = 0; i < 3; i++) {
      HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 400));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _clearDone?.cancel();
    super.dispose();
  }
}

class RestTimerCard extends StatelessWidget {
  final RestTimer timer;
  final AppStore store;
  const RestTimerCard({super.key, required this.timer, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([timer, store]),
      builder: (context, _) {
        final rem = timer.remaining;
        final secs = (rem.inMilliseconds / 1000).ceil();
        final progress = timer.running && timer.total > 0
            ? rem.inMilliseconds / (timer.total * 1000)
            : (timer.justFinished ? 1.0 : 1.0);
        final ring = timer.justFinished ? C.green : C.red;
        final big = timer.running
            ? '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}'
            : timer.justFinished
            ? 'GO'
            : '${store.restSeconds}';
        final small = timer.running
            ? 'Tap to restart'
            : timer.justFinished
            ? 'Next set'
            : 'Tap to rest';
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: C.mat,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: 'Start rest timer',
                child: GestureDetector(
                  onTap: () => timer.start(store.restSeconds),
                  child: SizedBox(
                    width: 132,
                    height: 132,
                    child: CustomPaint(
                      painter: _PlateRing(
                        progress,
                        ring,
                        timer.running || timer.justFinished,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(big, style: numeral(timer.running ? 40 : 44)),
                            if (!timer.running && !timer.justFinished)
                              Text(
                                'sec',
                                style: numeral(
                                  14,
                                  color: C.dust,
                                  w: FontWeight.w500,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              small,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rest between sets',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 60, label: Text('60s')),
                          ButtonSegment(value: 75, label: Text('75s')),
                          ButtonSegment(value: 90, label: Text('90s')),
                        ],
                        selected: {store.restSeconds},
                        onSelectionChanged: (s) => store.setRest(s.first),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: timer.running
                                ? () => timer.addTime(15)
                                : null,
                            child: const Text('+15s'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: timer.running || timer.justFinished
                                ? timer.stop
                                : null,
                            child: const Text('Stop'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A bumper-plate style ring: thick outer band that drains as rest counts down,
/// with a thin inner "hub" circle.
class _PlateRing extends CustomPainter {
  final double progress;
  final Color color;
  final bool active;
  _PlateRing(this.progress, this.color, this.active);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 8;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = C.steel
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..color = active ? color : color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.butt,
    );
    canvas.drawCircle(
      c,
      r - 14,
      Paint()
        ..color = C.rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _PlateRing o) =>
      o.progress != progress || o.color != color || o.active != active;
}
