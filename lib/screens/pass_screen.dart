import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/terraces.dart';
import '../engine/config.dart';
import '../routes.dart';
import '../state/progress_store.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.2 The Pass: the kitchen pass wall. Bands below the safe area:
/// header 14 %, upper rail 38 %, lower rail 40 %, footer 8 %.
class PassScreen extends StatefulWidget {
  const PassScreen({super.key});

  @override
  State<PassScreen> createState() => _PassScreenState();
}

// Image rows of the two rails in pass_bg.png (1080 × 1920).
const double _bgRailA = 499;
const double _bgRailB = 1190;
const double _bgW = 1080;
const double _bgH = 1920;
const double _bgCounterTop = 1795;

// Where the rails sit inside their bands.
const double _railInset = 24;

class _PassScreenState extends State<PassScreen> {
  PageController? _pc;
  double _fraction = 0;

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  PageController _controllerFor(double fraction, int initial) {
    if (_pc == null || (fraction - _fraction).abs() > 0.001) {
      final old = _pc;
      final page = old != null && old.hasClients ? (old.page ?? initial.toDouble()).round() : initial;
      _pc = PageController(viewportFraction: fraction, initialPage: page);
      _fraction = fraction;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    return _pc!;
  }

  void _open(String route, {Object? args}) {
    if (!isTopRoute(context)) return;
    Sound.play(Sfx.tap);
    Haptics.selection();
    Navigator.of(context).pushNamed(route, arguments: args);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final p = scope.progress;
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Palette.paper,
      body: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight - pad.top - pad.bottom;
        final headerH = h * 0.14;
        final upperH = h * 0.38;
        final lowerH = h * 0.40;
        final footerH = h - headerH - upperH - lowerH;
        final railA = pad.top + headerH + _railInset;
        final railB = pad.top + headerH + upperH + _railInset;

        // Scale pass_bg so its rails land on ours; else cover the width.
        var s = (railB - railA) / (_bgRailB - _bgRailA);
        if (_bgW * s < w) s = w / _bgW;
        final bgTop = railA - _bgRailA * s;
        final bgLeft = (w - _bgW * s) / 2;
        final counterTop = bgTop + _bgCounterTop * s;

        return Stack(children: [
          // Wall + heat lamps (the only gradient: real light, baked in the art).
          Positioned(top: counterTop, left: 0, right: 0, bottom: 0, child: const ColoredBox(color: kCounter)),
          Positioned(
            left: bgLeft,
            top: bgTop,
            width: _bgW * s,
            height: _bgH * s,
            child: const ArtImage('pass_bg.png', fit: BoxFit.fill),
          ),
          Positioned(top: railA - 6, left: 0, right: 0, child: const RailBar()),
          Positioned(top: railB - 6, left: 0, right: 0, child: const RailBar()),
          Positioned(
            top: pad.top,
            left: 0,
            right: 0,
            height: h,
            child: Column(children: [
              SizedBox(height: headerH, child: _header(p.pocket)),
              SizedBox(height: upperH, child: _upperRail(p, w, upperH)),
              SizedBox(height: lowerH, child: _lowerRail(p, w, lowerH)),
              SizedBox(height: footerH, child: _footer(p)),
            ]),
          ),
        ]);
      }),
    );
  }

  Widget _header(int pocket) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              label: 'Trayway',
              excludeSemantics: true,
              child: const FractionallySizedBox(
                heightFactor: 0.9,
                child: AspectRatio(
                  aspectRatio: 3,
                  child: ArtImage('logo.png',
                      alignment: Alignment.centerLeft,
                      fallback: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: PrintedTitle('Trayway'))),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: BeanPouch(beans: pocket))),
      ]),
    );
  }

  Widget _railLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 20),
        child: Text(text.toUpperCase(),
            style: TextStyles.small.copyWith(color: Palette.inkSoft, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
      );

  // ---- upper rail: terraces
  Widget _upperRail(ProgressStore p, double w, double bandH) {
    final current = terraceIndexOf(p.unlocked).clamp(0, kTerraces.length - 1);
    final ticketTop = _railInset - 8;
    final ticketH = bandH - ticketTop - 14;
    final ticketW = (ticketH * 0.62).clamp(118.0, 150.0);
    final fraction = ((ticketW + 18) / w).clamp(0.2, 1.0);
    final pc = _controllerFor(fraction, current);
    return Stack(children: [
      Positioned(left: 0, top: 2, child: _railLabel('Chapters')),
      Positioned.fill(
        top: ticketTop,
        child: PageView.builder(
          controller: pc,
          itemCount: kTerraces.length,
          padEnds: true,
          itemBuilder: (context, i) => Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: ticketW,
              height: ticketH,
              child: _TerraceTicket(
                index: i,
                current: i == current,
                onTap: p.isTerraceOpen(i) ? () => _open(Routes.checkPad, args: CheckPadArgs(i)) : null,
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  // ---- lower rail: the day (3 + 2, no scrolling)
  Widget _lowerRail(ProgressStore p, double w, double bandH) {
    final top = _railInset - 8;
    final rowGap = 22.0;
    final rowH = (bandH - top - rowGap - 12) / 2;
    final daily = p.dailyBoard;
    final tickets1 = <Widget>[
      _DayTicket(
        label: _dailyLabel(p, daily.twist),
        color: Palette.night,
        onTap: () => _open(Routes.dailyBoard),
        child: _DailyFace(twist: _twistName(daily.twist), regulars: p.regulars, done: p.dailyDoneToday),
      ),
      _DayTicket(
        label: p.nightOpen ? 'Night Service' : 'Night Service, opens after Bakery Corner',
        color: kNavy,
        onTap: p.nightOpen ? () => _open(Routes.nightService) : null,
        padding: const EdgeInsets.fromLTRB(6, 18, 6, 12),
        child: _NightFace(open: p.nightOpen),
      ),
      _DayTicket(
        label: 'Shop',
        color: Palette.kraft,
        onTap: () => _open(Routes.locker),
        child: const _IconFace(title: 'Shop', icon: 'key'),
      ),
    ];
    final tickets2 = <Widget>[
      _DayTicket(
        label: p.hasNewSachet ? 'Achievements, new achievement' : 'Achievements',
        onTap: () => _open(Routes.sachetTin),
        child: _TinFace(newSachet: p.hasNewSachet),
      ),
      _DayTicket(
        label: 'Settings',
        onTap: () => _open(Routes.staffRoom),
        child: const _IconFace(title: 'Settings', icon: 'pin'),
      ),
    ];
    Widget row(List<Widget> items, double width) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              SizedBox(width: width, height: rowH, child: items[i]),
            ]
          ],
        );
    final w3 = ((w - 32 - 20) / 3).clamp(90.0, 140.0);
    final w2 = ((w - 32 - 10) / 2).clamp(120.0, 180.0);
    return Stack(children: [
      Positioned(left: 0, top: 2, child: _railLabel('Daily')),
      // Second row of clips on a slim wire under the rail.
      Positioned(
        top: top + rowH + rowGap - 1,
        left: 24,
        right: 24,
        child: const RailBar(height: 6),
      ),
      Positioned(
        top: top,
        left: 0,
        right: 0,
        child: Column(children: [
          row(tickets1, w3),
          SizedBox(height: rowGap),
          row(tickets2, w2),
        ]),
      ),
    ]);
  }

  String _dailyLabel(ProgressStore p, Twist t) {
    final b = StringBuffer('Daily Challenge, ${_twistName(t)}, streak ${p.regulars}');
    if (p.dailyDoneToday) b.write(', Served today ✓');
    return b.toString();
  }

  Widget _footer(ProgressStore p) {
    final day = kWeekdays[p.clock().weekday - 1];
    return Center(
      child: Text("Juno's shift · $day",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyles.label.copyWith(color: Palette.ink)),
    );
  }
}

String _twistName(Twist t) => switch (t) {
      Twist.busyDay => 'Busy Day',
      Twist.vipDay => 'VIP Day',
      Twist.cupDay => 'Cup Day',
      Twist.none => 'Daily Challenge',
    };

/// Tall terrace ticket on the upper rail.
class _TerraceTicket extends StatelessWidget {
  const _TerraceTicket({required this.index, required this.current, required this.onTap});

  final int index;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    final t = kTerraces[index];
    final open = p.isTerraceOpen(index);
    final won = p.terraceWon(index);
    final saucers = p.terraceSaucers(index);
    final maxSaucers = t.shiftCount * 3;
    final String label;
    final Widget face;
    if (open) {
      label = '${t.name}. Levels $won/${t.shiftCount}. Stars $saucers/$maxSaucers';
      face = TicketPaper(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyles.heading.copyWith(fontSize: 18, height: 1.1)),
          const SizedBox(height: 6),
          Expanded(child: ArtImage('ticket_${t.id}.png', fit: BoxFit.contain)),
          const SizedBox(height: 6),
          const DashedRule(color: Palette.inkSoft, thickness: 1),
          const SizedBox(height: 6),
          Text('Levels $won/${t.shiftCount}',
              maxLines: 1, style: TextStyles.tabular(TextStyles.label.copyWith(fontSize: 13))),
          const SizedBox(height: 4),
          Row(children: [
            const InkIcon('saucer', size: 18),
            const SizedBox(width: 4),
            Text('$saucers/$maxSaucers',
                style: TextStyles.tabular(TextStyles.label.copyWith(fontSize: 13))),
          ]),
        ]),
      );
    } else {
      final prev = kTerraces[index - 1];
      final line = 'Opens after ${prev.name} level ${prev.lastShift}';
      label = '${t.name}. $line';
      face = TicketPaper(
        color: Palette.kraft,
        image: 'ticket_back.png',
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 16),
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          const InkIcon('padlock', size: 30),
          const SizedBox(height: 10),
          PaperChip(line),
        ]),
      );
    }
    return Sway(
      enabled: current && open,
      child: LiftTap(
        label: label,
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(top: 6, child: face),
          const Positioned(top: -4, left: 0, right: 0, child: Center(child: RailClip())),
        ]),
      ),
    );
  }
}

/// One of the five day tickets, clipped at the top.
class _DayTicket extends StatelessWidget {
  const _DayTicket({
    required this.label,
    required this.child,
    required this.onTap,
    this.color = Palette.paper,
    this.padding = const EdgeInsets.fromLTRB(8, 18, 8, 12),
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return LiftTap(
      label: label,
      onTap: onTap,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          top: 6,
          child: TicketPaper(
            color: color,
            padding: padding,
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: child),
          ),
        ),
        const Positioned(top: -4, left: 0, right: 0, child: Center(child: RailClip(width: 34))),
      ]),
    );
  }
}

const _chalk = Palette.paper;

class _DailyFace extends StatelessWidget {
  const _DailyFace({required this.twist, required this.regulars, required this.done});
  final String twist;
  final int regulars;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final head = TextStyles.heading.copyWith(color: _chalk, fontSize: 15, height: 1.1);
    final line = TextStyles.label.copyWith(color: _chalk, fontSize: 12);
    return SizedBox(
      width: 104,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Daily\nChallenge', style: head, maxLines: 2),
        const SizedBox(height: 6),
        Text(twist, style: line.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text('Streak $regulars', style: TextStyles.tabular(line)),
        if (done) ...[
          const SizedBox(height: 4),
          TickedText('Served today', style: line, tick: const Color(0xFF8CC98A)),
        ],
      ]),
    );
  }
}

class _NightFace extends StatelessWidget {
  const _NightFace({required this.open});
  final bool open;

  @override
  Widget build(BuildContext context) {
    final head = TextStyles.heading.copyWith(color: Palette.paper, fontSize: 15, height: 1.1);
    return SizedBox(
      width: 112,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(
          height: 18,
          width: 112,
          child: ArtImage('string_lights.png', fit: BoxFit.cover, alignment: Alignment.topLeft),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Text('Night\nService', style: head, maxLines: 2),
        ),
        if (!open) ...[
          const SizedBox(height: 8),
          Transform.rotate(
            angle: -0.06,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              color: Palette.paper,
              child: Text('After Bakery Corner',
                  style: TextStyles.small.copyWith(color: Palette.night, fontWeight: FontWeight.w800)),
            ),
          ),
        ] else ...[
          const SizedBox(height: 6),
          const InkIcon('lights', size: 26, color: Palette.butter),
        ],
      ]),
    );
  }
}

class _IconFace extends StatelessWidget {
  const _IconFace({required this.title, required this.icon});
  final String title;
  final String icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 104,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyles.heading.copyWith(fontSize: 15, height: 1.1), maxLines: 2),
          const SizedBox(height: 10),
          InkIcon(icon, size: 34),
        ]),
      );
}

class _TinFace extends StatelessWidget {
  const _TinFace({required this.newSachet});
  final bool newSachet;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 150,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(
              child: Text('Achievements', maxLines: 2, style: TextStyles.heading.copyWith(fontSize: 15, height: 1.1)),
            ),
            if (newSachet) ...[
              const SizedBox(width: 6),
              Container(
                width: 12,
                height: 12,
                decoration: const BoxDecoration(color: Palette.tomato, shape: BoxShape.circle),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: Stack(children: [
              for (var i = 0; i < 3; i++)
                Positioned(
                  left: i * 22.0,
                  child: Transform.rotate(angle: (i - 1) * 0.15, child: const InkIcon('sachet', size: 34)),
                ),
            ]),
          ),
        ]),
      );
}
