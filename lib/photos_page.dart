import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'backup.dart';
import 'capture_page.dart';
import 'program.dart';
import 'store.dart';
import 'theme.dart';

final _dateFmt = DateFormat('EEE d MMM yyyy');

class PhotosPage extends StatelessWidget {
  final AppStore store;
  final Programs prog;
  const PhotosPage({super.key, required this.store, required this.prog});

  Future<void> _delete(BuildContext context, CheckIn c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete check-in?'),
        content: Text(
          'The photos from ${_dateFmt.format(c.date)} will be removed from this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) store.deleteCheckIn(c);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.checkIns();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Progress photos'),
            actions: [
              if (list.length >= 2)
                IconButton(
                  tooltip: 'Compare two dates side by side',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ComparePage(store: store, checkIns: list),
                    ),
                  ),
                  icon: const Icon(Icons.compare),
                ),
              IconButton(
                tooltip: 'Backup and restore',
                onPressed: () => showBackupSheet(context, store, prog),
                icon: const Icon(Icons.cloud_sync_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            backgroundColor: C.green,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CapturePage(store: store)),
            ),
            icon: const Icon(Icons.photo_camera),
            label: const Text('New check-in'),
          ),
          body: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.accessibility_new,
                          size: 48,
                          color: C.rim,
                        ),
                        const SizedBox(height: 12),
                        Text('No check-ins yet', style: tt.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          'A check-in is three photos: front, side and back, lined up with a body guide. '
                          'Same spot, same light and same time of day make them easy to compare.',
                          textAlign: TextAlign.center,
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  itemCount: list.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0)
                      return _TimelineLauncher(
                        store: store,
                        count: list.length,
                      );
                    i -= 1;
                    final c = list[i];
                    final since = i + 1 < list.length
                        ? c.date.difference(list[i + 1].date).inDays
                        : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                DateFormat('d MMM yyyy').format(c.date),
                                style: numeral(26),
                              ),
                              const SizedBox(width: 10),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  since == null
                                      ? 'First check-in'
                                      : since == 0
                                      ? 'Same day as the previous one'
                                      : '$since day${since == 1 ? '' : 's'} after the previous one',
                                  style: tt.labelSmall,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Delete check-in',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                ),
                                onPressed: () => _delete(context, c),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (final p in poses) ...[
                                Expanded(
                                  child: _Thumb(
                                    store: store,
                                    checkIn: c,
                                    pose: p,
                                    label: p[0].toUpperCase() + p.substring(1),
                                    onTap: !c.has(p)
                                        ? null
                                        : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PoseTimelinePage(
                                                store: store,
                                                initialPose: p,
                                                initialCheckInId: c.id,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                                if (p != poses.last) const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _TimelineLauncher extends StatelessWidget {
  final AppStore store;
  final int count;
  const _TimelineLauncher({required this.store, required this.count});
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Swipe through one view at a time to spot changes',
            style: tt.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final p in poses) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            PoseTimelinePage(store: store, initialPose: p),
                      ),
                    ),
                    child: Text('All ${p}s'),
                  ),
                ),
                if (p != poses.last) const SizedBox(width: 8),
              ],
            ],
          ),
          if (count == 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Take another check-in later to see a change.',
                style: tt.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

/// Loads a stored progress photo (from file or browser storage) and shows it.
class PoseImage extends StatelessWidget {
  final AppStore store;
  final String id, pose;
  final BoxFit fit;
  final int? cacheWidth;
  const PoseImage({
    super.key,
    required this.store,
    required this.id,
    required this.pose,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: store.photoBytes(id, pose),
    builder: (context, snap) {
      final b = snap.data;
      if (b == null) return const SizedBox.expand();
      return Image.memory(
        b,
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
      );
    },
  );
}

class _Thumb extends StatelessWidget {
  final AppStore store;
  final CheckIn checkIn;
  final String pose, label;
  final VoidCallback? onTap;
  const _Thumb({
    required this.store,
    required this.checkIn,
    required this.pose,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              checkIn.has(pose)
                  ? PoseImage(
                      store: store,
                      id: checkIn.id,
                      pose: pose,
                      cacheWidth: 400,
                    )
                  : Container(
                      color: C.mat,
                      child: const Icon(Icons.image_not_supported_outlined),
                    ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black54],
                    ),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullPhoto extends StatelessWidget {
  final Widget image;
  final String title;
  const _FullPhoto({required this.image, required this.title});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      title: Text(title),
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
    ),
    body: SideSafe(
      child: InteractiveViewer(maxScale: 5, child: Center(child: image)),
    ),
  );
}

class ComparePage extends StatefulWidget {
  final AppStore store;
  final List<CheckIn> checkIns; // newest first
  const ComparePage({super.key, required this.store, required this.checkIns});
  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  late CheckIn _before = widget.checkIns.last;
  late CheckIn _after = widget.checkIns.first;
  String _pose = 'front';

  Widget _picker(CheckIn value, ValueChanged<CheckIn> onChanged) {
    return DropdownButton<CheckIn>(
      isExpanded: true,
      value: value,
      items: [
        for (final c in widget.checkIns)
          DropdownMenuItem(
            value: c,
            child: Text(DateFormat('d MMM yy').format(c.date)),
          ),
      ],
      onChanged: (c) => c != null ? onChanged(c) : null,
    );
  }

  Widget _photo(CheckIn c) {
    return !c.has(_pose)
        ? const Center(child: Text('No photo'))
        : InteractiveViewer(
            maxScale: 4,
            child: PoseImage(
              store: widget.store,
              id: c.id,
              pose: _pose,
              fit: BoxFit.contain,
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final days = _after.date.difference(_before.date).inDays.abs();
    return Scaffold(
      appBar: AppBar(title: Text('$days days apart')),
      body: SideSafe(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SegmentedButton<String>(
                segments: [
                  for (final p in poses)
                    ButtonSegment(
                      value: p,
                      label: Text(p[0].toUpperCase() + p.substring(1)),
                    ),
                ],
                selected: {_pose},
                onSelectionChanged: (s) => setState(() => _pose = s.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: _picker(_before, (c) => setState(() => _before = c)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _picker(_after, (c) => setState(() => _after = c)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _photo(_before)),
                  const SizedBox(width: 4),
                  Expanded(child: _photo(_after)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Swipe through one pose (front, side or back) across every check-in, oldest
/// to newest, to see change over time. Includes a scrubber and flipbook play.
class PoseTimelinePage extends StatefulWidget {
  final AppStore store;
  final String initialPose;
  final String? initialCheckInId;
  const PoseTimelinePage({
    super.key,
    required this.store,
    this.initialPose = 'front',
    this.initialCheckInId,
  });
  @override
  State<PoseTimelinePage> createState() => _PoseTimelinePageState();
}

class _PoseTimelinePageState extends State<PoseTimelinePage> {
  late String _pose = widget.initialPose;
  PageController? _pc;
  int _index = 0;
  Timer? _play;

  List<CheckIn> get _items => widget.store
      .checkIns()
      .where((c) => c.has(_pose))
      .toList()
      .reversed
      .toList(); // oldest first

  @override
  void initState() {
    super.initState();
    final items = _items;
    final i = widget.initialCheckInId == null
        ? items.length - 1
        : items.indexWhere((c) => c.id == widget.initialCheckInId);
    _index = i < 0 ? items.length - 1 : i;
    _pc = PageController(
      initialPage: _index.clamp(0, items.isEmpty ? 0 : items.length - 1),
    );
  }

  @override
  void dispose() {
    _play?.cancel();
    _pc?.dispose();
    super.dispose();
  }

  void _setPose(String p) {
    _stop();
    final current = _items.isEmpty
        ? null
        : _items[_index.clamp(0, _items.length - 1)].date;
    setState(() => _pose = p);
    final items = _items;
    // Stay near the same date when switching pose.
    var i = items.length - 1;
    if (current != null) {
      for (var k = 0; k < items.length; k++) {
        if (!items[k].date.isBefore(current)) {
          i = k;
          break;
        }
      }
    }
    _index = i < 0 ? 0 : i;
    _pc?.dispose();
    _pc = PageController(initialPage: _index);
  }

  void _go(int i) {
    if (_pc == null || !_pc!.hasClients) return;
    _pc!.jumpToPage(i);
  }

  void _togglePlay() {
    if (_play != null) {
      _stop();
      return;
    }
    final n = _items.length;
    if (n < 2) return;
    if (_index >= n - 1) _go(0);
    setState(() {
      _play = Timer.periodic(const Duration(milliseconds: 700), (_) {
        if (_index >= _items.length - 1) {
          _stop();
        } else {
          _go(_index + 1);
        }
      });
    });
  }

  void _stop() {
    _play?.cancel();
    setState(() => _play = null);
  }

  /// Body weight logged closest to [d] (within 3 days), if any.
  double? _weightNear(DateTime d) {
    double? best;
    var bestGap = 4;
    widget.store.weights.forEach((k, v) {
      final gap = parseDay(k)
          .difference(DateTime(d.year, d.month, d.day))
          .inDays
          .abs();
      if (gap < bestGap) {
        bestGap = gap;
        best = v;
      }
    });
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final items = _items;
    final n = items.length;
    final idx = n == 0 ? 0 : _index.clamp(0, n - 1);
    final first = n == 0 ? null : items.first;
    final cur = n == 0 ? null : items[idx];
    final w0 = first == null ? null : _weightNear(first.date);
    final w = cur == null ? null : _weightNear(cur.date);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Timeline'),
      ),
      body: SideSafe(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    for (final p in poses)
                      ButtonSegment(
                        value: p,
                        label: Text(p[0].toUpperCase() + p.substring(1)),
                      ),
                  ],
                  selected: {_pose},
                  onSelectionChanged: (s) => _setPose(s.first),
                ),
              ),
            ),
            Expanded(
              child: n == 0
                  ? Center(
                      child: Text(
                        'No $_pose photos yet.',
                        style: tt.bodyMedium?.copyWith(color: C.dust),
                      ),
                    )
                  : PageView.builder(
                      key: ValueKey(_pose),
                      controller: _pc,
                      itemCount: n,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (_, i) => InteractiveViewer(
                        maxScale: 4,
                        child: PoseImage(
                          store: widget.store,
                          id: items[i].id,
                          pose: _pose,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
            ),
            if (cur != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat('d MMM yyyy').format(cur.date),
                                  style: numeral(28),
                                ),
                                Text(
                                  idx == 0
                                      ? 'First ${_pose} photo'
                                      : 'Day ${cur.date.difference(first!.date).inDays + 1}, photo ${idx + 1} of $n',
                                  style: tt.labelMedium?.copyWith(
                                    color: C.dust,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (w != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${fmtKg(w)} kg',
                                  style: numeral(
                                    24,
                                    color: C.yellow,
                                    w: FontWeight.w600,
                                  ),
                                ),
                                if (w0 != null && idx > 0)
                                  Text(
                                    '${w - w0 > 0
                                        ? '+'
                                        : w - w0 < 0
                                        ? '−'
                                        : ''}${(w - w0).abs().toStringAsFixed(1)} kg since first',
                                    style: tt.labelSmall,
                                  ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous',
                            onPressed: idx > 0 ? () => _go(idx - 1) : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(
                            child: n < 2
                                ? const SizedBox()
                                : Slider(
                                    value: idx.toDouble(),
                                    min: 0,
                                    max: (n - 1).toDouble(),
                                    divisions: n - 1,
                                    activeColor: C.green,
                                    onChanged: (v) {
                                      _stop();
                                      _go(v.round());
                                    },
                                  ),
                          ),
                          IconButton(
                            tooltip: 'Next',
                            onPressed: idx < n - 1 ? () => _go(idx + 1) : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                          IconButton.filled(
                            tooltip: _play == null
                                ? 'Play as a flipbook'
                                : 'Pause',
                            style: IconButton.styleFrom(
                              backgroundColor: C.green,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: n < 2 ? null : _togglePlay,
                            icon: Icon(
                              _play == null ? Icons.play_arrow : Icons.pause,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
