import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'food_page.dart';
import 'keyboard_done.dart';
import 'notifications.dart';
import 'photos_page.dart';
import 'program.dart';
import 'program_page.dart';
import 'rest_timer.dart';
import 'store.dart';
import 'theme.dart';
import 'weight_page.dart';
import 'workout_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: C.mat,
    ),
  );
  final store = AppStore();
  await store.load();
  await RestNotifier.instance.init();
  await store.syncReminders();
  final prog = Programs();
  await prog.load();
  runApp(GymApp(store: store, prog: prog));
}

class GymApp extends StatelessWidget {
  final AppStore store;
  final Programs prog;
  const GymApp({super.key, required this.store, required this.prog});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gymmy',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Wide screens (unfolded iPhone Duo, tablets) get two-column layouts, so use the
      // full width there; in between (e.g. split view, web) keep a phone-sized column.
      // Pages keep content clear of a side camera column themselves (SideSafe, the
      // shell's SafeArea), so backgrounds and bars can run under it.
      builder: (context, child) => ColoredBox(
        color: C.floor,
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: box.maxWidth >= kWideLayout ? double.infinity : 640,
              ),
              child: KeyboardDone(child: SideColumnMask(child: child!)),
            ),
          ),
        ),
      ),
      home: HomeShell(store: store, prog: prog),
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppStore store;
  final Programs prog;
  const HomeShell({super.key, required this.store, required this.prog});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  final _timer = RestTimer();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fitOrientation();
  }

  // Phones stay upright; a big screen (unfolded iPhone Duo, tablet) can turn either way.
  // Re-checked whenever the screen changes, e.g. folding or unfolding.
  bool? _big;
  void _fitOrientation() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final v = views.first;
    final size = v.physicalSize / v.devicePixelRatio;
    final big = size.shortestSide >= 600;
    if (big == _big) return;
    _big = big;
    SystemChrome.setPreferredOrientations(
      big ? DeviceOrientation.values : [DeviceOrientation.portraitUp],
    );
  }

  @override
  void didChangeMetrics() => _fitOrientation();

  // Keep the 7-day reminder window rolling forward each time the app is opened.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.store.syncReminders();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.dispose();
    super.dispose();
  }

  NavigationDestination _dest(
    IconData off,
    IconData on,
    String label,
    Color c,
  ) => NavigationDestination(
    icon: Icon(off, color: C.dust),
    selectedIcon: Icon(on, color: c),
    label: label,
  );

  @override
  Widget build(BuildContext context) {
    final pages = [
      // Program may run under a side camera column below the clock (iPhone Duo
      // front screen); the other tabs stay clear of it.
      SideSafe(
        flow: true,
        child: ProgramPage(
          store: widget.store,
          progs: widget.prog,
          timer: _timer,
          goToTab: (i) => setState(() => _tab = i),
        ),
      ),
      // These tabs are single-column: on a wide screen keep them at a readable width.
      SideSafe(
        child: _Readable(WorkoutPage(store: widget.store, timer: _timer)),
      ),
      SideSafe(child: _Readable(WeightPage(store: widget.store))),
      SideSafe(
        child: _Readable(FoodPage(store: widget.store, progs: widget.prog)),
      ),
      SideSafe(
        child: _Readable(PhotosPage(store: widget.store, prog: widget.prog)),
      ),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        left: false,
        right:
            false, // sides: the rest bar runs edge to edge, the tabs stay clear
        child: Column(
          children: [
            // Rest keeps counting after leaving a workout; show it on every tab
            // (the Free log tab has its own timer card).
            if (_tab != 1) MiniRestBar(timer: _timer, showIdle: false),
            Expanded(
              child: IndexedStack(index: _tab, children: pages),
            ),
          ],
        ),
      ),
      // Ends before a side camera/status column (iPhone Duo front screen).
      bottomNavigationBar: SideSafe(
        flow: true,
        fill: true,
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            _dest(
              Icons.event_note_outlined,
              Icons.event_note,
              'Program',
              C.red,
            ),
            _dest(
              Icons.fitness_center_outlined,
              Icons.fitness_center,
              'Free log',
              C.blue,
            ),
            _dest(
              Icons.monitor_weight_outlined,
              Icons.monitor_weight,
              'Weight',
              C.yellow,
            ),
            _dest(Icons.restaurant_outlined, Icons.restaurant, 'Food', C.chalk),
            _dest(
              Icons.photo_camera_outlined,
              Icons.photo_camera,
              'Photos',
              C.green,
            ),
          ],
        ),
      ),
    );
  }
}

/// Centres a single-column page at a comfortable width on wide screens.
class _Readable extends StatelessWidget {
  final Widget child;
  const _Readable(this.child);
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: child,
    ),
  );
}
