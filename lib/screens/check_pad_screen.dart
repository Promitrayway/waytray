import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/layouts.dart';
import '../data/shifts.dart';
import '../data/terraces.dart';
import '../engine/config.dart';
import '../routes.dart';
import '../state/progress_store.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.3 Check Pad: a guest-check pad page (−1°) with one ruled row per
/// sitting. Auto-scrolls to the next unwon open sitting (butter swipe).
class CheckPadScreen extends StatefulWidget {
  const CheckPadScreen({super.key, required this.args});

  final CheckPadArgs args;

  @override
  State<CheckPadScreen> createState() => _CheckPadScreenState();
}

class _CheckPadScreenState extends State<CheckPadScreen> {
  final _targetKey = GlobalKey();
  bool _scrolled = false;

  Terrace get _terrace => kTerraces[widget.args.terraceIndex];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _targetKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, alignment: 0.35, duration: Duration.zero);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    final t = _terrace;
    final shifts = shiftsOfTerrace(widget.args.terraceIndex);
    int? next;
    for (final s in shifts) {
      if (p.isShiftOpen(s.number) && p.saucers(s.number) == 0) {
        next = s.number;
        break;
      }
    }
    var target = next;
    if (target == null) {
      for (final s in shifts) {
        if (p.isShiftOpen(s.number)) target = s.number;
      }
    }

    return Scaffold(
      backgroundColor: Palette.kraft,
      body: PaperBackground(
        color: Palette.kraft,
        child: SafeArea(
          child: Column(children: [
            SheetTopBar(title: t.name),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: Transform.rotate(
                  angle: -1 * math.pi / 180,
                  child: TicketPaper(
                    tooth: 4,
                    padding: EdgeInsets.zero,
                    child: CustomPaint(
                      painter: _PadMarginPainter(),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(88, 0, 18, 12),
                            child: Text(t.tip, style: TextStyles.body.copyWith(color: Palette.inkSoft)),
                          ),
                          _FloorStrip(terraceId: t.id),
                          const SizedBox(height: 4),
                          for (final s in shifts)
                            _SittingRow(
                              key: s.number == target ? _targetKey : null,
                              config: s,
                              progress: p,
                              next: s.number == next,
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Thin strip of the terrace's floor tile art.
class _FloorStrip extends StatelessWidget {
  const _FloorStrip({required this.terraceId});
  final String terraceId;

  @override
  Widget build(BuildContext context) {
    const h = 22.0;
    return SizedBox(
      height: h,
      child: PaperBackground.grain
          ? DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/art/floor_$terraceId.png'),
                  repeat: ImageRepeat.repeatX,
                  alignment: Alignment.topLeft,
                  scale: 158 / h,
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Check-pad ruling: a double tomato line down the left margin.
class _PadMarginPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Palette.tomato.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(74, 0), Offset(74, size.height), p);
    canvas.drawLine(const Offset(77, 0), Offset(77, size.height), p);
  }

  @override
  bool shouldRepaint(_PadMarginPainter old) => false;
}

class _SittingRow extends StatelessWidget {
  const _SittingRow({super.key, required this.config, required this.progress, required this.next});

  final ShiftConfig config;
  final ProgressStore progress;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final n = config.number;
    final open = progress.isShiftOpen(n);
    final best = progress.bestBeans(n);
    final saucers = progress.saucers(n);
    final rows = kLayoutRows[config.layoutId]!;
    final puddles = rows.any((r) => r.contains('~'));
    final dessert = rows.any((r) => r.contains('D'));

    final features = <(String, String)>[
      if (config.rushAt.isNotEmpty) ('bus', 'tour bus'),
      if (config.cat) ('cat', 'Biscuit the cat'),
      if (config.cup) ('cup', 'Quick Cup'),
      if (puddles) ('puddle', 'puddles'),
      if (config.vip > 0) ('vip', 'VIPs'),
      if (dessert) ('dessert', 'dessert bar'),
    ];
    final ink = open ? Palette.ink : Palette.inkSoft;

    final label = StringBuffer('Level $n');
    if (open) {
      label.write(', ${config.tables} tables');
      for (final f in features) {
        label.write(', ${f.$2}');
      }
      if (best > 0) label.write(', Best $best');
      label.write(', $saucers of 3 stars');
    } else {
      label.write(', Win Level ${n - 1} first');
    }

    final number = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text('Level $n',
            maxLines: 1,
            style: TextStyles.tabular(TextStyles.title.copyWith(fontSize: 21, color: next ? Palette.night : ink))));

    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x401F4E4D), width: 1)),
      ),
      child: Row(children: [
        SizedBox(
          width: 96,
          child: next
              ? CustomPaint(
                  painter: _ButterSwipe(),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2), child: number),
                )
              : Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: number),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: open
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const InkIcon('table', size: 20),
                      const SizedBox(width: 2),
                      Text('${config.tables}', style: TextStyles.tabular(TextStyles.label)),
                    ]),
                    for (final f in features) InkIcon(f.$1, size: 20),
                  ]),
                  if (best > 0) ...[
                    const SizedBox(height: 3),
                    Text('Best ${formatBeans(best)}',
                        maxLines: 1,
                        style: TextStyles.tabular(TextStyles.small.copyWith(color: Palette.inkSoft, fontSize: 13))),
                  ],
                ])
              : Row(children: [
                  const InkIcon('padlock', size: 20, color: Palette.inkSoft),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('Win Level ${n - 1} first',
                        maxLines: 2, style: TextStyles.label.copyWith(color: Palette.inkSoft)),
                  ),
                ]),
        ),
        if (open) ...[
          const SizedBox(width: 6),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: SaucerStamp(earned: i < saucers, size: 20),
            ),
        ],
      ]),
    );

    return LiftTap(
      label: label.toString(),
      onTap: open
          ? () {
              if (!isTopRoute(context)) return;
              Sound.play(Sfx.tap);
              Haptics.selection();
              Navigator.of(context).pushNamed(Routes.shift, arguments: ShiftArgs(shiftConfig(n)));
            }
          : null,
      child: row,
    );
  }
}

/// Butter highlighter swipe behind the next sitting's number.
class _ButterSwipe extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.18)
      ..lineTo(size.width, size.height * 0.08)
      ..lineTo(size.width - 2, size.height * 0.92)
      ..lineTo(2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Palette.butter);
  }

  @override
  bool shouldRepaint(_ButterSwipe old) => false;
}
