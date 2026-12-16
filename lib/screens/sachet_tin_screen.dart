import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/sachets.dart';
import '../data/terraces.dart';
import '../state/progress_store.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.9 Sachet Tin: a round tin seen from above, lid off. Two tabs:
/// Sachets (3-column grid) and Tally (stat rows). Opening clears the dot.
class SachetTinScreen extends StatefulWidget {
  const SachetTinScreen({super.key});

  @override
  State<SachetTinScreen> createState() => _SachetTinScreenState();
}

class _SachetTinScreenState extends State<SachetTinScreen> {
  int _tab = 0;
  bool _cleared = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cleared) return;
    _cleared = true;
    final progress = AppScope.read(context).progress;
    WidgetsBinding.instance.addPostFrameCallback((_) => progress.clearNewSachet());
  }

  void _select(int i) {
    if (i == _tab) return;
    Sound.play(Sfx.tap);
    Haptics.selection();
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    final won = p.sachets;
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            const SheetTopBar(title: 'Achievements'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                _Tab(label: 'Awards', selected: _tab == 0, onTap: () => _select(0)),
                const SizedBox(width: 8),
                _Tab(label: 'Stats', selected: _tab == 1, onTap: () => _select(1)),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  _TinLid(won: won.length),
                  const SizedBox(height: 20),
                  if (_tab == 0) _SachetGrid(won: won) else _Tally(progress: p),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 96),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: selected ? Palette.tomato : Colors.transparent, width: 3),
            ),
          ),
          child: Text(label,
              style: TextStyles.heading.copyWith(
                  fontSize: 18, color: selected ? Palette.ink : Palette.inkSoft,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
        ),
      ),
    );
  }
}

/// The tin from above with its lid off; the count sits in the cream middle.
class _TinLid extends StatelessWidget {
  const _TinLid({required this.won});
  final int won;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        label: '$won of ${kSachets.length} achievements',
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: 188,
          child: Stack(alignment: Alignment.center, children: [
            const Positioned.fill(child: ArtImage('tin.png')),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$won/${kSachets.length}', style: TextStyles.tabular(TextStyles.display.copyWith(fontSize: 40))),
              Text('unlocked', style: TextStyles.label.copyWith(color: Palette.inkSoft)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _SachetGrid extends StatelessWidget {
  const _SachetGrid({required this.won});
  final Map<String, DateTime> won;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 12.0;
      final w = (box.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: 16,
        children: [
          for (var i = 0; i < kSachets.length; i++)
            SizedBox(width: w, child: _Sachet(info: kSachets[i], date: won[kSachets[i].id], tilt: i)),
        ],
      );
    });
  }
}

String _date(DateTime d) => '${d.day} ${kMonths[d.month - 1].substring(0, 3)} ${d.year}';

class _Sachet extends StatelessWidget {
  const _Sachet({required this.info, required this.date, required this.tilt});
  final SachetInfo info;
  final DateTime? date;
  final int tilt;

  @override
  Widget build(BuildContext context) {
    final got = date != null;
    final angle = ((tilt * 37) % 5 - 2) * 0.6 * math.pi / 180;
    return Semantics(
      label: got ? '${info.name}, won ${_date(date!)} ✓' : '${info.name}, not yet. ${info.condition}',
      excludeSemantics: true,
      child: Column(children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: got
              ? Transform.rotate(
                  angle: angle,
                  child: ArtImage('sachet_${info.id}.png',
                      fallback: const ColoredBox(color: Palette.kraft)),
                )
              : CustomPaint(
                  painter: _DottedOutline(),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: Text(info.condition,
                          textAlign: TextAlign.center,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyles.small.copyWith(color: Palette.inkSoft)),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(info.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyles.label.copyWith(
                fontSize: 13, fontWeight: FontWeight.w800, color: got ? Palette.ink : Palette.inkSoft)),
        if (got)
          Text(_date(date!), style: TextStyles.tabular(TextStyles.small.copyWith(color: Palette.inkSoft))),
      ]),
    );
  }
}

class _DottedOutline extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Palette.inkSoft
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const step = 7.0;
    void dots(Offset a, Offset b) {
      final len = (b - a).distance;
      final n = (len / step).floor();
      for (var i = 0; i <= n; i++) {
        final o = Offset.lerp(a, b, i / n)!;
        canvas.drawCircle(o, 1.1, p);
      }
    }

    final r = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    dots(r.topLeft, r.topRight);
    dots(r.topRight, r.bottomRight);
    dots(r.bottomRight, r.bottomLeft);
    dots(r.bottomLeft, r.topLeft);
  }

  @override
  bool shouldRepaint(_DottedOutline old) => false;
}

class _Tally extends StatelessWidget {
  const _Tally({required this.progress});
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final s = progress.stats;
    final rows = <(String, int)>[
      ('Levels played', s.shiftsPlayed),
      ('Levels won', s.shiftsWon),
      ('Plates served', s.platesServed),
      ('Beans earned', s.totalBeans),
      ('Best Hot Streak', s.bestStreak),
      ('Upset guests', s.huffs),
      ('Biscuit meetings', s.catBumps),
      ('Quick Cups', s.cupsTaken),
      ('VIPs served', s.vipServed),
      ('Best daily streak', progress.regularsBest),
    ];
    final line = TextStyles.label.copyWith(fontSize: 15);
    Widget row(String label, int v) => Semantics(
          label: '$label ${formatBeans(v)}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(label, style: line, maxLines: 2)),
              const SizedBox(width: 12),
              Text(formatBeans(v), style: TextStyles.tabular(line.copyWith(fontWeight: FontWeight.w800))),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in rows) row(r.$1, r.$2),
      const SizedBox(height: 8),
      const DashedRule(),
      const SizedBox(height: 16),
      Text('Night Service best', style: TextStyles.heading.copyWith(fontSize: 18)),
      const SizedBox(height: 4),
      for (var i = 0; i < kTerraces.length; i++) row(kTerraces[i].name, progress.nightBest(i)),
    ]);
  }
}
