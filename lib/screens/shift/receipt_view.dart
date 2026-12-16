import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../audio/sound.dart';
import '../../data/terraces.dart';
import '../../engine/config.dart';
import '../../engine/engine.dart';
import '../../game/sprites.dart';
import '../../state/progress_store.dart';
import '../../theme/palette.dart';
import '../../theme/text_styles.dart';
import '../../widgets/paper.dart';
import 'hud.dart';

/// Receipt (GDD §3.6): a till receipt printing up from the bottom with the
/// sitting's lines, BEANS, saucers stamped one by one, stickers and buttons.
class ReceiptView extends StatefulWidget {
  const ReceiptView({
    super.key,
    required this.config,
    required this.result,
    required this.outcome,
    required this.reduceMotion,
    required this.onPass,
    this.onAgain,
    this.onNext,
    this.nightBest = 0,
  });

  final ShiftConfig config;
  final ShiftResult result;
  final RecordOutcome outcome;
  final bool reduceMotion;
  final VoidCallback onPass;
  final VoidCallback? onAgain;
  final VoidCallback? onNext;

  /// Night Service best for this terrace (after saving).
  final int nightBest;

  static const tips = [
    'Sweep two tables per trip.',
    'Grab plates as they come up.',
    "Tap a table when you're in a hurry.",
  ];
  static int _tipTurn = 0;

  @override
  State<ReceiptView> createState() => _ReceiptViewState();
}

class _ReceiptViewState extends State<ReceiptView> with SingleTickerProviderStateMixin {
  late final AnimationController _feed;
  int _stamped = 0;
  Timer? _timer;
  late final String _tip;

  bool get _campaign => widget.config.mode == ShiftMode.campaign;

  @override
  void initState() {
    super.initState();
    _tip = ReceiptView.tips[ReceiptView._tipTurn++ % ReceiptView.tips.length];
    _feed = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    final saucers = _campaign ? widget.outcome.saucers : 0;
    final opened = _campaign && widget.outcome.unlockedNext;
    if (widget.reduceMotion) {
      _feed.value = 1;
      _stamped = saucers;
      if (opened) Sound.play(Sfx.unlock);
    } else {
      _feed.forward().whenComplete(() {
        if (!mounted) return;
        if (saucers == 0) {
          if (opened) Sound.play(Sfx.unlock);
          return;
        }
        _timer = Timer.periodic(const Duration(milliseconds: 250), (t) {
          if (!mounted) return t.cancel();
          setState(() => _stamped++);
          Sound.play(Sfx.stamp);
          if (_stamped >= saucers) {
            t.cancel();
            // The next sitting's ticket is now on the rail.
            if (opened) _timer = Timer(const Duration(milliseconds: 300), () => Sound.play(Sfx.unlock));
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _feed.dispose();
    super.dispose();
  }

  String get _header {
    final r = widget.result;
    switch (widget.config.mode) {
      case ShiftMode.campaign:
        if (widget.outcome.won) return 'Level complete!';
        return r.closedEarly ? 'Level failed' : 'Time\'s up';
      case ShiftMode.special:
        return r.closedEarly ? 'Level failed' : 'Daily Challenge complete!';
      case ShiftMode.lateRush:
      case ShiftMode.tutorial:
        return 'Night Service — ${clockText(r.seconds.floor())} on the floor';
    }
  }

  String get _sittingName => switch (widget.config.mode) {
        ShiftMode.campaign => '${kTerraces[widget.config.terraceIndex].name} · Level ${widget.config.number}',
        ShiftMode.special => 'Daily Challenge',
        _ => 'Night Service · ${kTerraces[widget.config.terraceIndex].name}',
      };

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final o = widget.outcome;
    final mode = widget.config.mode;
    final hasBus = widget.config.rushAt.isNotEmpty || mode == ShiftMode.lateRush;
    final lines = <(String, String)>[
      ('Plates served', '${r.served}'),
      ('Best Hot Streak', '${r.bestStreak}'),
      if (hasBus) ('Tour Bus beans', groupDigits(r.rushBeans)),
      ('Upset guests', '${r.huffs}'),
      if (mode == ShiftMode.special && o.dailyBonus > 0) ('Daily bonus', '+${o.dailyBonus}'),
      if (mode == ShiftMode.special) ('Streak', '${o.regulars} ${o.regulars == 1 ? 'day' : 'days'}'),
      if (mode == ShiftMode.lateRush) ('Best', groupDigits(widget.nightBest)),
    ];

    final (Widget primary, List<Widget> links) = switch (mode) {
      ShiftMode.campaign when o.won && widget.onNext != null => (
          StampButton(label: 'Next Level', onPressed: _tap(widget.onNext!), expand: true),
          [
            if (widget.onAgain != null) PrintedLink(label: 'Again', onPressed: _tap(widget.onAgain!)),
            PrintedLink(label: 'Home', onPressed: _tap(widget.onPass)),
          ]
        ),
      ShiftMode.special => (StampButton(label: 'Home', onPressed: _tap(widget.onPass), expand: true), <Widget>[]),
      _ => (
          StampButton(label: 'Again', onPressed: widget.onAgain == null ? null : _tap(widget.onAgain!), expand: true),
          [PrintedLink(label: 'Home', onPressed: _tap(widget.onPass))]
        ),
    };

    final paper = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrintedTitle(_header, style: TextStyles.title.copyWith(fontSize: 28)),
        const SizedBox(height: 6),
        Text(_sittingName, style: TextStyles.label.copyWith(color: Palette.inkSoft)),
        if (mode == ShiftMode.campaign && !o.won) ...[
          const SizedBox(height: 8),
          Text(_tip, style: TextStyles.body.copyWith(color: Palette.inkSoft)),
        ],
        const SizedBox(height: 16),
        for (final (label, value) in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(child: Text(label, style: TextStyles.label)),
              Text(value, style: TextStyles.tabular(TextStyles.label)),
            ]),
          ),
        const SizedBox(height: 10),
        const _DashedRule(),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const Expanded(child: Text('BEANS', style: TextStyles.display)),
          Semantics(
            label: '${r.beans} beans',
            excludeSemantics: true,
            child: Text(groupDigits(r.beans), style: TextStyles.tabular(TextStyles.display)),
          ),
        ]),
        if (_campaign) ...[
          const SizedBox(height: 14),
          Semantics(
            label: '${o.saucers} of 3 stars',
            excludeSemantics: true,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _StampIn(
                    key: ValueKey('saucer$i${i < _stamped}'),
                    animate: !widget.reduceMotion && i < _stamped,
                    child: SaucerStamp(earned: i < _stamped, size: 40),
                  ),
                ),
            ]),
          ),
        ],
        for (final s in o.newSachets) ...[
          const SizedBox(height: 12),
          _SachetSlip(name: s.name, animate: !widget.reduceMotion),
        ],
        const SizedBox(height: 20),
        primary,
        if (links.isNotEmpty) ...[
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: links),
          ),
        ],
      ],
    );

    final edge = Sprites.get('receipt_edge');
    final receipt = Stack(clipBehavior: Clip.none, children: [
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PaperBackground(
          child: Padding(padding: const EdgeInsets.fromLTRB(24, 24, 24, 12), child: paper),
        ),
        // Torn bottom edge.
        SizedBox(
          height: 6,
          child: edge != null
              ? CustomPaint(painter: _EdgePainter(edge))
              : ClipPath(
                  clipper: const TornEdgeClipper(tooth: 6),
                  child: Container(color: Palette.paper),
                ),
        ),
      ]),
      if (o.newBest)
        Positioned(
          right: -6,
          top: -14,
          child: Transform.rotate(
            angle: 0.12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Palette.butter, borderRadius: BorderRadius.circular(2)),
              child: Text('Best!', style: TextStyles.heading.copyWith(color: Palette.night)),
            ),
          ),
        ),
    ]);

    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: Palette.night.withValues(alpha: 0.55))),
      Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(_feed),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Material(type: MaterialType.transparency, child: receipt),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  VoidCallback _tap(VoidCallback f) => () {
        Sound.play(Sfx.tap);
        f();
      };
}

/// A printed dashed rule.
class _DashedRule extends StatelessWidget {
  const _DashedRule();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(double.infinity, 2), painter: _DashPainter());
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Palette.ink
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 1), Offset(math.min(x + 5, size.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// A saucer landing (scale 1.4 → 1, 260 ms ease-out-back).
class _StampIn extends StatelessWidget {
  const _StampIn({super.key, required this.animate, required this.child});
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.4, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, s, c) => Transform.scale(scale: s, child: c),
      child: child,
    );
  }
}

/// The "Achievement unlocked: …" slip sliding in.
class _SachetSlip extends StatelessWidget {
  const _SachetSlip({required this.name, required this.animate});
  final String name;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final slip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.butter,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(children: [
        const InkIcon('sachet', size: 26, color: Palette.night),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Achievement unlocked: $name',
              style: TextStyles.label.copyWith(color: Palette.night, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
    if (!animate) return slip;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, t, c) => FractionalTranslation(translation: Offset(t, 0), child: c),
      child: slip,
    );
  }
}

/// The `receipt_edge` sprite (360×18 px, teeth down) tiled at 3 px per dp.
class _EdgePainter extends CustomPainter {
  _EdgePainter(this.image);
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..filterQuality = FilterQuality.medium;
    const w = 120.0;
    for (var x = 0.0; x < size.width; x += w) {
      final dw = math.min(w, size.width - x);
      canvas.drawImageRect(image, Rect.fromLTWH(0, 0, dw * 3, 18), Rect.fromLTWH(x, 0, dw, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.image != image;
}
