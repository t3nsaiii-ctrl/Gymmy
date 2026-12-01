import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'body_overlay.dart';
import 'photos_page.dart' show PoseImage;
import 'store.dart';
import 'theme.dart';

const poseTips = {
  'front': 'Face the camera, arms slightly away from your body. Line up head, shoulders and hips with the guide.',
  'side': 'Turn 90° (same side every time). Stretch your arms straight out in front at shoulder height.',
  'back':
      'Face away from the camera. Same stance and distance as the front photo.',
};

/// Guided 3-photo check-in: front → side → back, with a body-frame overlay,
/// optional "ghost" of the previous photo, and a self-timer.
class CapturePage extends StatefulWidget {
  final AppStore store;
  const CapturePage({super.key, required this.store});
  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> {
  List<CameraDescription> _cams = [];
  CameraController? _ctl;
  late final String _id = widget.store.newCheckInId();
  int _step = 0;
  int _selfTimer = 0; // no timer unless picked
  int? _countdown;
  bool _ghost = true;
  bool _busy = false;
  String? _error;
  Uint8List? _review;

  String get _pose => poses[_step];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _cams = await availableCameras();
      if (_cams.isEmpty) {
        setState(() => _error = 'No camera found');
        return;
      }
      final back = _cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cams.first,
      );
      await _open(back);
    } on CameraException catch (e) {
      setState(() => _error = 'Camera unavailable: ${e.description ?? e.code}');
    }
  }

  Future<void> _open(CameraDescription d) async {
    final old = _ctl;
    final c = CameraController(d, ResolutionPreset.high, enableAudio: false);
    _ctl = null;
    setState(() {});
    await old?.dispose();
    try {
      await c.initialize();
      try {
        await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      } catch (_) {} // not supported in browsers
    } on CameraException catch (e) {
      setState(() => _error = 'Camera unavailable: ${e.description ?? e.code}');
      return;
    }
    if (!mounted) return;
    setState(() => _ctl = c);
  }

  void _switchCamera() {
    if (_cams.length < 2 || _ctl == null) return;
    final cur = _ctl!.description;
    final next = _cams.firstWhere(
      (c) => c.lensDirection != cur.lensDirection,
      orElse: () => cur,
    );
    _open(next);
  }

  Future<void> _shoot() async {
    if (_ctl == null || _busy) return;
    setState(() => _busy = true);
    for (var i = _selfTimer; i > 0; i--) {
      if (!mounted) return;
      setState(() => _countdown = i);
      HapticFeedback.selectionClick();
      if (i <= 3) SystemSound.play(SystemSoundType.click);
      await Future.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    setState(() => _countdown = null);
    try {
      final x = await _ctl!.takePicture();
      final bytes = await x.readAsBytes();
      await widget.store.savePhoto(_id, _pose, bytes);
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _review = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not take photo: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _keep() {
    setState(() {
      _review = null;
      if (_step < poses.length - 1) {
        _step++;
      } else {
        Navigator.pop(context, true);
      }
    });
  }

  void _retake() {
    widget.store.deletePhoto(_id, _pose);
    setState(() => _review = null);
  }

  @override
  void dispose() {
    _ctl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final front = _ctl?.description.lensDirection == CameraLensDirection.front;
    final ghost = _ghost
        ? widget.store.latestWith(_pose, excludingId: _id)
        : null;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${_step + 1}/3 · ${_pose[0].toUpperCase()}${_pose.substring(1)}',
        ),
        actions: [
          IconButton(
            tooltip: 'Show last photo as ghost',
            onPressed: () => setState(() => _ghost = !_ghost),
            icon: Icon(_ghost ? Icons.layers : Icons.layers_clear),
          ),
          IconButton(
            tooltip: 'Switch camera',
            onPressed: _switchCamera,
            icon: const Icon(Icons.cameraswitch),
          ),
        ],
      ),
      body: SideSafe(
        child: _error != null
            ? Center(
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.white),
                ),
              )
            : _review != null
            ? _reviewView()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      poseTips[_pose]!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  Expanded(
                    child: _ctl == null
                        ? const Center(child: CircularProgressIndicator())
                        : Center(
                            child: AspectRatio(
                              aspectRatio: 1 / _ctl!.value.aspectRatio,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CameraPreview(_ctl!),
                                  if (ghost != null)
                                    Opacity(
                                      opacity: 0.3,
                                      child: Transform.flip(
                                        flipX: front,
                                        child: PoseImage(
                                          store: widget.store,
                                          id: ghost.id,
                                          pose: _pose,
                                        ),
                                      ),
                                    ),
                                  CustomPaint(
                                    painter: BodyOverlayPainter(_pose),
                                  ),
                                  if (_countdown != null)
                                    Center(
                                      child: Text(
                                        '$_countdown',
                                        style: const TextStyle(
                                          fontSize: 120,
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          shadows: [Shadow(blurRadius: 12)],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                  ),
                  _controls(),
                ],
              ),
      ),
    );
  }

  Widget _controls() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: DropdownButton<int>(
                  value: _selfTimer,
                  dropdownColor: Colors.grey.shade900,
                  style: const TextStyle(color: Colors.white),
                  underline: const SizedBox(),
                  icon: const Icon(Icons.timer, color: Colors.white),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('No timer ')),
                    DropdownMenuItem(value: 3, child: Text('3 s ')),
                    DropdownMenuItem(value: 5, child: Text('5 s ')),
                    DropdownMenuItem(value: 10, child: Text('10 s ')),
                  ],
                  onChanged: (v) => setState(() => _selfTimer = v ?? 0),
                ),
              ),
            ),
            GestureDetector(
              onTap: _shoot,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 5),
                  color: _busy ? Colors.white38 : Colors.white24,
                ),
              ),
            ),
            const Expanded(child: SizedBox()),
          ],
        ),
      ),
    );
  }

  Widget _reviewView() {
    return Column(
      children: [
        Expanded(child: Center(child: Image.memory(_review!))),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _retake,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retake'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _keep,
                    icon: const Icon(Icons.check),
                    label: Text(
                      _step < poses.length - 1
                          ? 'Next: ${poses[_step + 1]}'
                          : 'Finish',
                    ),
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
