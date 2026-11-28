import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gym_tracker/feel_notes.dart';
import 'package:gym_tracker/theme.dart';

Future<void> loadFont(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) { l.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer))); }
  await l.load();
}

// Sample week: Mon feel 5, Wed feel 4, Thu feel 6, Sat (today) nothing yet.
const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const feels = <int?>[5, null, 4, 6, null, null, null];
const trained = [true, false, true, true, false, false, false];
const todayIdx = 5;

Widget card(BuildContext c, String tag, Widget child) {
  final tt = Theme.of(c).textTheme;
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text(tag, style: numeral(22, color: C.red))),
    Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      decoration: BoxDecoration(color: C.mat, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Text('This week', style: tt.titleMedium), const Spacer(), Text('23 Nov – 29 Nov', style: tt.labelSmall)]),
        const SizedBox(height: 10),
        child,
      ]),
    ),
  ]);
}

Widget stat(BuildContext c, String v, String l, {Color color = C.chalk}) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v, style: numeral(26, color: color)),
        const SizedBox(height: 2),
        Text(l, style: Theme.of(c).textTheme.labelSmall),
      ]),
    );

// A: three stats + "How you felt" row of the week's emojis
Widget optA(BuildContext c) {
  final tt = Theme.of(c).textTheme;
  return card(c, 'A · Feel row', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      stat(c, '3', 'Workouts'),
      stat(c, '−0.5', 'kg vs last wk', color: C.green),
      stat(c, '2', 'Week streak', color: C.red),
    ]),
    const Divider(height: 22),
    Row(children: [
      Text('How you felt', style: tt.labelMedium?.copyWith(color: C.dust)),
      const SizedBox(width: 12),
      for (final f in feels.whereType<int>()) Padding(padding: const EdgeInsets.only(right: 6), child: Text(feelEmoji(f)!, style: const TextStyle(fontSize: 22))),
      const Spacer(),
      Text('Mostly good', style: tt.labelMedium?.copyWith(color: C.yellow, fontWeight: FontWeight.w600)),
    ]),
  ]));
}

// B: Mon–Sun strip, each training day shows its feel emoji
Widget optB(BuildContext c) {
  final tt = Theme.of(c).textTheme;
  return card(c, 'B · Week strip', Column(children: [
    Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: Column(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: trained[i] ? C.steel : Colors.transparent,
              border: Border.all(color: i == todayIdx ? C.red : (trained[i] ? C.green : C.rim), width: i == todayIdx ? 2.5 : 1.5),
            ),
            alignment: Alignment.center,
            child: trained[i]
                ? (feels[i] != null ? Text(feelEmoji(feels[i])!, style: const TextStyle(fontSize: 20)) : const Icon(Icons.check, color: C.green, size: 18))
                : null,
          ),
          const SizedBox(height: 4),
          Text(days[i], style: tt.labelSmall?.copyWith(color: i == todayIdx ? C.chalk : C.dust)),
        ])),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      stat(c, '3', 'Workouts'),
      stat(c, '−0.5', 'kg vs last wk', color: C.green),
      stat(c, '2', 'Week streak', color: C.red),
    ]),
  ]));
}

// C: average feel as a word + 6-step meter (no decimals)
Widget optC(BuildContext c) {
  final tt = Theme.of(c).textTheme;
  const avg = 5; // rounded
  return card(c, 'C · Feel meter', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      stat(c, '3', 'Workouts'),
      stat(c, '−0.5', 'kg vs last wk', color: C.green),
      stat(c, '2', 'Week streak', color: C.red),
    ]),
    const SizedBox(height: 14),
    Row(children: [
      Text(feelEmoji(avg)!, style: const TextStyle(fontSize: 24)),
      const SizedBox(width: 8),
      Text('Feeling ${feelScale[avg - 1].$2.toLowerCase()}', style: tt.titleSmall),
      const Spacer(),
      Text('avg of 3 workouts', style: tt.labelSmall),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      for (var i = 1; i <= 6; i++) ...[
        Expanded(child: Container(height: 8, decoration: BoxDecoration(
          color: i <= avg ? Color.lerp(C.yellow, C.green, (i - 1) / 5) : C.steel,
          borderRadius: BorderRadius.circular(4)))),
        if (i < 6) const SizedBox(width: 4),
      ],
    ]),
    const SizedBox(height: 4),
    Row(children: [Text('Weak', style: tt.labelSmall), const Spacer(), Text('Strong', style: tt.labelSmall)]),
  ]));
}

// D: one-line chips, plain words
Widget optD(BuildContext c) {
  Widget chip(String t, {String? lead, Color color = C.chalk}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: C.steel, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (lead != null) Padding(padding: const EdgeInsets.only(right: 6), child: Text(lead, style: const TextStyle(fontSize: 16))),
          Text(t, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14)),
        ]),
      );
  return card(c, 'D · Chips', Wrap(spacing: 8, runSpacing: 8, children: [
    chip('3 workouts', lead: '🏋️'),
    chip('Feeling good', lead: '😄'),
    chip('−0.5 kg vs last week', color: C.green),
    chip('2-week streak', lead: '🔥', color: C.red),
  ]));
}

void main() {
  testWidgets('summary options', (t) async {
    await t.runAsync(() async {
      await loadFont('BarlowCondensed', ['assets/fonts/BarlowCondensed-600.ttf','assets/fonts/BarlowCondensed-700.ttf']);
      await loadFont('Barlow', ['assets/fonts/Barlow-400.ttf','assets/fonts/Barlow-500.ttf','assets/fonts/Barlow-600.ttf']);
      await loadFont('MaterialIcons', ['/home/claude/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
      await loadFont('Noto Color Emoji', ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf']);
    });
    t.view.physicalSize = const Size(1080, 3000);
    t.view.devicePixelRatio = 2.75;
    final theme = buildTheme().copyWith(textTheme: buildTheme().textTheme.apply(fontFamilyFallback: ['Noto Color Emoji']));
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: theme, home: Scaffold(
      body: Builder(builder: (c) => ListView(padding: const EdgeInsets.all(16), children: [
        optA(c), const SizedBox(height: 22), optB(c), const SizedBox(height: 22), optC(c), const SizedBox(height: 22), optD(c),
      ])),
    )));
    await t.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/summary_options.png'));
  });
}
