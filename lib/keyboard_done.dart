import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// iPhone number pads have no Done/Return key, so the keyboard can't be closed.
/// This puts a slim "Done" bar on top of the keyboard on iOS while a text box
/// has focus, and closes the keyboard when you tap empty space (all platforms).
/// The bar's height is added to the keyboard inset so pages keep the focused
/// box above it.
class KeyboardDone extends StatefulWidget {
  final Widget child;
  const KeyboardDone({super.key, required this.child});
  static const barHeight = 44.0;

  /// Closes the keyboard and drops focus. Used when a set is ticked and when the
  /// app leaves or comes back to the front, so a field can't stay focused after Android has
  /// hidden the keyboard (which left a blank gap where the keyboard had been).
  static void release() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  @override
  State<KeyboardDone> createState() => _KeyboardDoneState();
}

class _KeyboardDoneState extends State<KeyboardDone>
    with WidgetsBindingObserver {
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Android: leaving the app with the keyboard open could bring the page back with
  // a stale keyboard height (blank gap until a field is tapped). Close the
  // keyboard as the app leaves the screen, and again on return, so no height is
  // left behind. (Not on `inactive`, which also fires for the notification shade.)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      KeyboardDone.release();
    }
  }

  void _focusChanged() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    final editing =
        ctx != null && ctx.findAncestorStateOfType<EditableTextState>() != null;
    if (editing != _editing && mounted) setState(() => _editing = editing);
  }

  static void _close() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom;
    final show =
        defaultTargetPlatform == TargetPlatform.iOS && _editing && keyboard > 0;
    final page = GestureDetector(
      // Only fires when nothing under the finger wants the tap (empty space).
      behavior: HitTestBehavior.translucent,
      onTap: _close,
      child: widget.child,
    );
    if (!show) return page;
    return Stack(
      children: [
        MediaQuery(
          data: mq.copyWith(
            viewInsets: mq.viewInsets.copyWith(
              bottom: keyboard + KeyboardDone.barHeight,
            ),
          ),
          child: page,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: keyboard,
          height: KeyboardDone.barHeight,
          child: Material(
            color: C.mat,
            child: Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: C.steel)),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _close,
                style: TextButton.styleFrom(foregroundColor: C.red),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
