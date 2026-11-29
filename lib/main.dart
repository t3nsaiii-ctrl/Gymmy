import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.mat,
  ));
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
      // On a wide screen (web on a computer) keep the phone-sized layout centred.
      builder: (context, child) => ColoredBox(
        color: const Color(0xFF101215),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: child,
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
  }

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

  NavigationDestination _dest(IconData off, IconData on, String label, Color c) =>
      NavigationDestination(icon: Icon(off, color: C.dust), selectedIcon: Icon(on, color: c), label: label);

  @override
  Widget build(BuildContext context) {
    final pages = [
      ProgramPage(
          store: widget.store, progs: widget.prog, timer: _timer, goToTab: (i) => setState(() => _tab = i)),
      WorkoutPage(store: widget.store, timer: _timer),
      WeightPage(store: widget.store),
      PhotosPage(store: widget.store, prog: widget.prog),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Rest keeps counting after leaving a workout; show it on every tab
            // (the Free log tab has its own timer card).
            if (_tab != 1) MiniRestBar(timer: _timer, showIdle: false),
            Expanded(child: IndexedStack(index: _tab, children: pages)),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          _dest(Icons.event_note_outlined, Icons.event_note, 'Program', C.red),
          _dest(Icons.fitness_center_outlined, Icons.fitness_center, 'Free log', C.blue),
          _dest(Icons.monitor_weight_outlined, Icons.monitor_weight, 'Weight', C.yellow),
          _dest(Icons.photo_camera_outlined, Icons.photo_camera, 'Photos', C.green),
        ],
      ),
    );
  }
}
