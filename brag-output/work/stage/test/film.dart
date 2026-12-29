import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pocketcode/src/project/providers/project_providers.dart';
import 'package:pocketcode/src/project/ui/project_page.dart';
import 'package:pocketcode/src/review/models/diff_file.dart';
import 'package:pocketcode/src/review/providers/diff_providers.dart';
import 'package:pocketcode/src/review/ui/diff_file_page.dart';
import 'package:pocketcode/src/run/models/run_row.dart';
import 'package:pocketcode/src/run/models/run_stream_state.dart';
import 'package:pocketcode/src/run/providers/run_actions.dart';
import 'package:pocketcode/src/run/providers/run_stream.dart';
import 'package:pocketcode/src/run/run_feed.dart';
import 'package:pocketcode/src/run/ui/run_page.dart';
import 'package:pocketcode/src/tasks/models/pending_approval.dart';
import 'package:pocketcode/src/tasks/models/started_task.dart';
import 'package:pocketcode/src/tasks/models/task_detail.dart';
import 'package:pocketcode/src/tasks/models/task_stream_state.dart';
import 'package:pocketcode/src/tasks/providers/new_task_controller.dart';
import 'package:pocketcode/src/tasks/providers/task_provider.dart';
import 'package:pocketcode/src/tasks/providers/task_stream.dart';
import 'package:pocketcode/src/tasks/task_feed.dart';
import 'package:pocketcode/src/tasks/ui/task_page.dart';
import 'package:pocketcode/src/theme/app_theme.dart';

const fps = 30, total = 600;
const bg = Color(0xFF0B0B0F), ink = Color(0xFFECECEC), muted = Color(0xFF9AA0AA);
const violet = Color(0xFF8B87F5), green = Color(0xFF22C55E);
const branch = 'claude/order-confetti', file = 'lib/order/shipped_page.dart';
const prompt = 'Throw confetti when an order ships';

// ---- demo data fed to the app's own screens --------------------------------
FeedItem _f(int s, FeedKind k, String t, [String? b]) => FeedItem(seq: s, kind: k, title: t, body: b);

class DemoTask extends TaskStream {
  static DemoTask? live;
  @override
  TaskStreamState build(String taskId) {
    live = this;
    return TaskStreamState(connected: true, caughtUp: true, status: 'running', pending: const [], items: [
      _f(1, FeedKind.lifecycle, 'Task started', branch),
      _f(2, FeedKind.assistant, 'Claude', "I'll add a confetti burst to the shipped screen."),
    ]);
  }
  void ask() => state = state.copyWith(status: 'waiting', pending: const [
        PendingApproval(toolUseId: 'a', toolName: 'Bash', input: {'command': 'flutter pub add confetti'})
      ]);
  void add(FeedItem i, {String? status}) => state = state.copyWith(items: [...state.items, i], status: status);
  @override
  Future<void> decide(String id, {required bool allow, String? reason}) async =>
      state = state.copyWith(status: 'running', pending: const [],
          items: [...state.items, _f(3, FeedKind.lifecycle, 'Permission allow')]);
}

class DemoNew extends NewTaskController {
  @override
  Future<StartedTask?> create(String projectId, String prompt,
      {String? title, String? model, String? baseRef, String? permissionMode}) async {
    state = const AsyncLoading();
    return null;
  }
}

class DemoRunActions extends RunActions {
  @override
  Future<RunRow?> activeRun(String projectId, {String? taskId}) async =>
      const RunRow(id: 'r', projectId: 'p', status: 'running', branch: branch);
}

class DemoRun extends RunStream {
  static DemoRun? live;
  int n = 10;
  @override
  RunStreamState build(String runId) {
    live = this;
    return const RunStreamState(connected: true, caughtUp: true, status: 'running', lines: [
      RunLine(seq: 1, kind: RunLineKind.lifecycle, text: 'Installing on phone…'),
      RunLine(seq: 2, kind: RunLineKind.success, text: 'App started'),
      RunLine(seq: 3, kind: RunLineKind.console, text: 'INFO  order 1042 ready'),
      RunLine(seq: 4, kind: RunLineKind.log, text: 'flutter: ShippedPage opened'),
    ]);
  }
  void add(RunLineKind k, String t, String status) =>
      state = state.copyWith(lines: [...state.lines, RunLine(seq: n++, kind: k, text: t)], status: status);
}

const patch = '''@@ -12,9 +12,17 @@ class ShippedPage
 class _ShippedPageState
     extends State<ShippedPage> {
+  final _confetti = ConfettiController(
+    duration: const Duration(seconds: 2),
+  );
+
   @override
   void initState() {
     super.initState();
+    _confetti.play();
   }
@@ -31,6 +39,9 @@ Widget build
   children: [
-    const Text('Order shipped.'),
+    ConfettiWidget(
+      confettiController: _confetti,
+    ),
+    const Text('Order shipped!'),
     OrderSummary(order: order),
   ],''';

final overrides = [
  taskStreamProvider('t').overrideWith(DemoTask.new),
  newTaskControllerProvider.overrideWith(DemoNew.new),
  runActionsProvider.overrideWith(DemoRunActions.new),
  runStreamProvider('r').overrideWith(DemoRun.new),
  taskDetailProvider('t').overrideWith((ref) async => _task('t', branch, 'running')),
  projectTasksProvider('p').overrideWith((ref) async => [
        _task('1', 'claude/fix-cart-total', 'done'),
        _task('2', 'claude/dark-mode-menu', 'done'),
        _task('3', 'claude/faster-checkout', 'done'),
        _task('4', 'claude/rye-out-of-stock', 'done'),
        _task('5', 'claude/pickup-reminders', 'done'),
      ]),
  projectBranchesProvider('p').overrideWith((ref) async => (base: 'main', branches: ['main'])),
  fileDiffProvider('t', file).overrideWith(
      (ref) async => const FileDiff(path: file, binary: false, truncated: false, patch: patch)),
  diffSummaryProvider('t').overrideWith((ref) async => const <DiffFileSummary>[]),
];
TaskDetail _task(String id, String b, String s) =>
    TaskDetail.fromJson({'id': id, 'projectId': 'p', 'status': s, 'branch': b, 'prompt': '', 'createdAt': ''});

// ---- helpers ---------------------------------------------------------------
double seg(double t, double a, double b, [Curve c = Curves.easeInOutCubic]) =>
    c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
double mix(double a, double b, double k) => a + (b - a) * k;

/// Camera keys: time the move starts, duration, phone centre, scale, tilt.
class Cam {
  const Cam(this.t, this.d, this.x, this.y, this.s, this.r);
  final double t, d, x, y, s, r;
}
const cams = [
  Cam(0, .01, 1335, 1170, 2.55, 0),
  Cam(3.25, .85, 1400, 552, 1.14, .0),
  Cam(6.85, .65, 1380, 338, 1.62, 0),
  Cam(9.85, .65, 575, 790, 1.9, 0),
  Cam(12.85, .65, 1345, 790, 1.9, 0),
  Cam(14.85, .6, 1400, 552, 1.14, 0),
];
({double x, double y, double s}) camAt(double t) {
  var x = cams[0].x, y = cams[0].y, s = cams[0].s;
  for (final c in cams.skip(1)) {
    final k = seg(t, c.t, c.t + c.d, Curves.easeInOutQuart);
    x = mix(x, c.x, k); y = mix(y, c.y, k); s = mix(s, c.s, k);
  }
  return (x: x, y: y, s: s * (1 + .012 * math.sin(t * .9)));
}

class Film extends StatefulWidget {
  const Film({super.key});
  @override
  State<Film> createState() => FilmState();
}

class FilmState extends State<Film> {
  double t = 0;
  void go(double v) => setState(() => t = v);

  late final List<Widget> pages = [
    _page(const TaskPage(taskId: 't')),
    _page(const ProjectPage(projectId: 'p', projectName: 'Crumb Bakery')),
    _page(const DiffFilePage(taskId: 't', path: file)),
    _page(const RunPage(taskId: 't')),
  ];
  Widget _page(Widget w) => Builder(
      builder: (c) => MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme(c).dark, home: w));

  // Screen changes, each on a bar line.
  static const cuts = [7.0, 10.0, 13.0, 15.0];

  @override
  Widget build(BuildContext context) {
    final c = camAt(t);
    final beat = (t * 2) % 1, pulse = math.exp(-beat * 5);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: bg,
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(
            left: c.x - 900, top: 540 - 900, width: 1800, height: 1800,
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Color.lerp(violet, green, seg(t, 15.4, 15.9) * (1 - seg(t, 17, 18)))!
                      .withValues(alpha: .20 + .05 * pulse),
                  violet.withValues(alpha: 0)]))),
          ),
          Positioned(
            left: c.x - 205, top: c.y - 432, width: 410, height: 864,
            child: Transform.scale(scale: c.s, child: _phone()),
          ),
          ..._words(),
        ]),
      ),
    );
  }

  Widget _phone() => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1D1D24),
          borderRadius: BorderRadius.circular(56),
          border: Border.all(color: const Color(0xFF4A4A57), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0xB0000000), blurRadius: 60, offset: Offset(0, 30))],
        ),
        padding: const EdgeInsets.all(8.5),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(47),
          child: MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), padding: EdgeInsets.only(top: 44, bottom: 18),
                platformBrightness: Brightness.dark, textScaler: TextScaler.noScaling),
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: bg),
              for (var i = 0; i < 5; i++) _screen(i),
              const Positioned(top: 14, left: 30, child: Text('9:41', style: TextStyle(
                  fontFamily: 'Poppins', fontWeight: FontWeight.w600, fontSize: 14, color: ink))),
              const Positioned(top: 12, right: 28, child: Row(children: [
                Icon(Icons.signal_cellular_alt, size: 16, color: ink), SizedBox(width: 4),
                Icon(Icons.battery_full, size: 16, color: ink)])),
              const Positioned(top: 13, left: 186, width: 18, height: 18, child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black, shape: BoxShape.circle))),
              ..._taps(),
            ]),
          ),
        ),
      );

  Widget _screen(int i) {
    final inK = i == 0 ? 1.0 : seg(t, cuts[i - 1] - .15, cuts[i - 1] + .3, Curves.easeOutCubic);
    final outK = i == 4 ? 0.0 : seg(t, cuts[i] - .15, cuts[i] + .3, Curves.easeOutCubic);
    return Positioned.fill(
      child: Offstage(
        offstage: outK >= 1 || (inK <= 0),
        child: Transform.translate(
          offset: Offset(390 * (1 - inK) - 390 * outK, 0),
          child: i < 4
              ? Stack(fit: StackFit.expand, children: [pages[i], if (i == 2) _diffCover()])
              : _bakery(),
        ),
      ),
    );
  }

  // Reveals the diff one line at a time, then gets out of the way.
  Widget _diffCover() {
    final shown = ((t - 10.4) / .075).clamp(0, 40).floor();
    return Positioned(top: 100 + shown * 18.2, left: 0, right: 0, bottom: 0, child: const ColoredBox(color: bg));
  }

  List<Widget> _taps() {
    Widget tap(double at, double x, double y) {
      final a = seg(t, at - .45, at - .1, Curves.easeOut) * (1 - seg(t, at + .05, at + .16));
      if (a <= 0) return const SizedBox();
      final press = seg(t, at - .1, at, Curves.easeIn) * (1 - seg(t, at + .05, at + .2));
      final d = 50 - 12 * press, up = 26 * (1 - seg(t, at - .45, at - .08, Curves.easeOutCubic));
      return Positioned(left: x - d / 2, top: y - d / 2 + up, width: d, height: d,
          child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: (.28 + .25 * press) * a),
              border: Border.all(color: Colors.white.withValues(alpha: .8 * a), width: 1.5)))));
    }
    return [tap(2.75, tapAt[0].dx, tapAt[0].dy), tap(9.25, tapAt[1].dx, tapAt[1].dy), tap(14.75, 365, 72)];
  }
  static List<Offset> tapAt = [const Offset(80, 220), const Offset(358, 790)];

  // The stand-in app that the live run is showing.
  Widget _bakery() {
    final pop = seg(t, 15.5, 15.9, Curves.easeOutBack);
    TextStyle s(double z, FontWeight w, Color c) =>
        TextStyle(fontFamily: 'Poppins', fontSize: z, fontWeight: w, color: c, height: 1.25);
    const brown = Color(0xFF3B2314);
    return ColoredBox(
      color: const Color(0xFFFFF4E3),
      child: Stack(fit: StackFit.expand, children: [
        const Positioned(top: 0, left: 0, right: 0, height: 100, child: ColoredBox(color: Color(0xFFF2B35E))),
        Positioned(top: 56, left: 22, child: Text('Crumb Bakery', style: s(19, FontWeight.w700, brown))),
        Positioned(top: 200, left: 0, right: 0, child: Column(children: [
          Transform.scale(scale: .7 + .3 * pop, child: Container(width: 150, height: 150,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF2B35E)),
              child: const Icon(Icons.bakery_dining, size: 96, color: brown))),
          const SizedBox(height: 28),
          Text('Order shipped!', style: s(30, FontWeight.w700, brown)),
          const SizedBox(height: 6),
          Text('It smells great.', style: s(16, FontWeight.w400, const Color(0xFF7A5B45))),
        ])),
        Positioned(left: 22, right: 22, bottom: 96, child: Container(padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Icon(Icons.local_shipping, color: Color(0xFFD9822B), size: 30), const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Order 1042', style: s(16, FontWeight.w600, brown)),
                Text('2 sourdough, 1 rye', style: s(13, FontWeight.w400, const Color(0xFF7A5B45)))])),
            ]))),
        for (final at in [15.5, 17.0, 18.5]) CustomPaint(painter: Confetti(t - at, (at * 2).round())),
      ]),
    );
  }

  // ---- words --------------------------------------------------------------
  List<Widget> _words() => [
        _line('Claude needs', 110, 330, 92, -1, 3.05), _line('a yes.', 110, 440, 92, -1, 3.05, c: violet),
        _line("You're not at", 110, 610, 56, .75, 3.05, c: muted), _line('your desk.', 110, 680, 56, .85, 3.05, c: muted),
        _line('PocketCode', 110, 350, 124, 3.75, 6.7),
        _line('Claude Code runs on your Mac.', 116, 540, 46, 4.25, 6.7), _line('This is the remote.', 116, 606, 46, 5.0, 6.7, c: violet),
        _line('Ask for it.', 110, 420, 112, 7.25, 9.75), _line('From the bus is fine.', 116, 575, 46, 7.75, 9.75, c: muted),
        _line('Read the diff.', 1050, 420, 108, 10.25, 12.75), _line('Then commit and push it.', 1056, 575, 46, 10.75, 12.75, c: muted),
        _line('See it live.', 110, 420, 112, 13.25, 16.75), _line('Hot reload, on your actual phone.', 116, 575, 44, 14.0, 16.75, c: muted),
        _line('PocketCode', 110, 330, 124, 17.0, 99),
        _line('Your Mac does the work.', 116, 520, 50, 17.5, 99), _line('You take the credit.', 116, 592, 50, 18.0, 99, c: violet),
        _line('Drive Claude Code from your phone.', 116, 720, 32, 18.25, 99, c: muted),
      ];

  Widget _line(String text, double x, double y, double size, double a, double b, {Color c = ink}) {
    if (t < a || t > b + .25) return const SizedBox();
    final words = text.split(' ');
    final out = seg(t, b, b + .22, Curves.easeIn);
    return Positioned(left: x, top: y - 24 * out, child: Row(children: [
      for (var i = 0; i < words.length; i++)
        () {
          final k = seg(t, a + i * .05, a + i * .05 + .35, Curves.easeOutCubic);
          return Transform.translate(offset: Offset(0, 40 * (1 - k)),
              child: Text(words[i] + (i < words.length - 1 ? ' ' : ''), style: TextStyle(
                  fontFamily: 'Poppins', fontSize: size, height: 1.15, letterSpacing: -size * .025,
                  fontWeight: size > 70 ? FontWeight.w700 : FontWeight.w500,
                  color: c.withValues(alpha: k * (1 - out)))));
        }(),
    ]));
  }
}

class Confetti extends CustomPainter {
  Confetti(this.t, this.seed);
  final double t;
  final int seed;
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final r = math.Random(seed);
    const cols = [Color(0xFF8B87F5), Color(0xFF22C55E), Color(0xFFEF4444), Color(0xFFF2B35E), Color(0xFF38BDF8), Color(0xFFF472B6)];
    for (var i = 0; i < 170; i++) {
      final left = i.isEven, a = (left ? -1.15 : -math.pi + 1.15) + (r.nextDouble() - .5) * .9;
      final v = 620 + r.nextDouble() * 760, delay = r.nextDouble() * .18, spin = r.nextDouble() * 12, w = 7 + r.nextDouble() * 7;
      final u = t - delay;
      if (u <= 0) continue;
      final drag = (1 - math.exp(-2.6 * u)) / 2.6;
      final x = (left ? 0 : size.width) + math.cos(a) * v * drag + math.sin(u * 3 + i) * 9;
      final y = size.height * .72 + math.sin(a) * v * drag + 78 * u * u;
      canvas.save(); canvas.translate(x, y); canvas.rotate(spin + u * (4 + spin * .3));
      canvas.scale(1, math.cos(u * 7 + spin).abs() * .8 + .2);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: w * .62), Paint()..color = cols[i % 6]);
      canvas.restore();
    }
  }
  @override
  bool shouldRepaint(Confetti o) => o.t != t;
}

// ---- driver: real taps and typing, then one captured frame per 1/30 s -------
Future<void> _font(String fam, String path) async =>
    (FontLoader(fam)..addFont(File(path).readAsBytes().then((b) => ByteData.sublistView(b)))).load();

void film(String name, Set<int> Function() frames, {String? raw}) {
  testWidgets(name, (tester) async {
    debugDisableShadows = false;
    tester.view..physicalSize = const Size(1920, 1080)..devicePixelRatio = 1;
    final want = frames(), last = want.reduce(math.max);
    await tester.runAsync(() async {
      GoogleFonts.config.allowRuntimeFetching = false;
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) { await _font('Poppins', 'google_fonts/Poppins-$w.ttf'); }
      await _font('MaterialIcons', 'fonts/MaterialIcons-Regular.otf');
      await _font('monospace', 'fonts/SFNSMono.ttf');
      for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700]) { GoogleFonts.poppins(fontWeight: w); }
      GoogleFonts.poppinsTextTheme();
      await GoogleFonts.pendingFonts();
    });
    final edge = GlobalKey(), film = GlobalKey<FilmState>();
    await tester.pumpWidget(ProviderScope(overrides: overrides, child: RepaintBoundary(key: edge, child: Film(key: film))));
    await tester.pump(); await tester.pump();
    Offset inPhone(Finder f) {
      final box = tester.renderObject<RenderBox>(f);
      final host = tester.renderObject<RenderBox>(find.byType(ClipRRect).first);
      return box.localToGlobal(box.size.center(Offset.zero), ancestor: host);
    }
    final sink = raw == null ? null : File(raw).openSync(mode: FileMode.write);
    TestGesture? g;
    for (var i = 0; i <= last; i++) {
      final t = i / fps;
      bool at(double s) => i == (s * fps).round();
      if (at(.1)) DemoTask.live!.ask();
      if (at(.3)) FilmState.tapAt[0] = inPhone(find.text('Allow once'));
      if (at(2.75)) g = await tester.startGesture(tester.getCenter(find.text('Allow once')));
      if (at(2.85)) { await g!.up(); }
      if (at(3.5)) DemoTask.live!.add(_f(4, FeedKind.tool, 'Tool · Bash', '{"command":"flutter pub add confetti"}'));
      if (at(4.5)) DemoTask.live!.add(_f(5, FeedKind.tool, 'Tool · Edit', '{"file_path":"$file"}'));
      if (at(5.5)) DemoTask.live!.add(_f(6, FeedKind.result, 'Result', 'Orders now ship with confetti.'));
      if (at(6.0)) DemoTask.live!.add(_f(7, FeedKind.lifecycle, 'Task done'), status: 'done');
      final field = find.descendant(of: find.byType(ProjectPage), matching: find.byType(TextField));
      if (t >= 7.5 && t <= 9.0) {
        final n = ((t - 7.5) / 1.3 * prompt.length).clamp(0, prompt.length).floor();
        await tester.enterText(field, prompt.substring(0, n));
      }
      if (at(8.0)) FilmState.tapAt[1] = inPhone(find.descendant(of: find.byType(ProjectPage), matching: find.byIcon(Icons.arrow_upward)));
      if (at(9.25)) g = await tester.startGesture(tester.getCenter(find.descendant(of: find.byType(ProjectPage), matching: find.byIcon(Icons.arrow_upward))));
      if (at(9.33)) { await g!.up(); }
      if (at(13.5)) DemoRun.live!.add(RunLineKind.reload, 'Auto-reloading after edit…', 'reloading');
      if (at(14.0)) DemoRun.live!.add(RunLineKind.success, 'Reloaded in 230ms', 'running');
      film.currentState!.go(t);
      await tester.pump(i == 0 ? Duration.zero : Duration(microseconds: 1000000 ~/ fps));
      if (!want.contains(i)) continue;
      await tester.runAsync(() async {
        final b = edge.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage();
        if (sink != null) {
          sink.writeFromSync((await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List());
        } else {
          File('../stills/${i.toString().padLeft(3, '0')}.png').writeAsBytesSync(
              (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        }
        img.dispose();
      });
    }
    sink?.closeSync();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    debugDisableShadows = true;
  }, timeout: const Timeout(Duration(minutes: 5)));
}
