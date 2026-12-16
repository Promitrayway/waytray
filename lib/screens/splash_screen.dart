import 'dart:async';

import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.1 "Opening the shutters": the wordmark prints in two passes —
/// the teal pass slides in from 6 dp off-register and snaps, then the tomato
/// tray swoosh draws left to right (900 ms). Tap skips. Reduce motion: a
/// static logo for 700 ms.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Timer? _timer;
  bool _started = false;
  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppScope.reduceMotion(context)) {
      _c.value = 1;
      _timer = Timer(const Duration(milliseconds: 700), _go);
    } else {
      _c.forward();
      _timer = Timer(const Duration(milliseconds: 1300), _go);
    }
  }

  void _go() {
    if (_left || !mounted) return;
    _left = true;
    _timer?.cancel();
    final done = AppScope.read(context).progress.firstDayDone;
    Navigator.of(context).pushReplacementNamed(done ? Routes.pass : Routes.firstDay);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _go,
        child: PaperBackground(
          child: SafeArea(
            child: Center(
              child: Semantics(
                label: 'Trayway',
                header: true,
                excludeSemantics: true,
                child: LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - 48).clamp(200.0, 420.0);
                  return SizedBox(
                    width: w,
                    height: w / 3,
                    child: AnimatedBuilder(animation: _c, builder: (_, _) => _logo(w)),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo(double w) {
    if (!PaperBackground.grain) {
      return const Center(child: PrintedTitle('Trayway', style: TextStyles.display));
    }
    final t = _c.value;
    // Teal pass: 0–500 ms, off-register by 6 dp, lands with a little overshoot.
    final a = Curves.easeOutBack.transform((t / 0.55).clamp(0.0, 1.0));
    final fade = (t / 0.2).clamp(0.0, 1.0);
    final off = Offset(6, 6) * (1 - a);
    // Swoosh: 400–900 ms, drawn left to right.
    final reveal = Curves.easeOutCubic.transform(((t - 0.44) / 0.56).clamp(0.0, 1.0));
    const split = 0.70;
    return Stack(fit: StackFit.expand, children: [
      ClipRect(
        clipper: _RectFraction(0, 0, 1, split),
        child: Transform.translate(
          offset: off,
          child: Opacity(opacity: fade, child: const ArtImage('logo.png', fit: BoxFit.contain)),
        ),
      ),
      ClipRect(
        clipper: _RectFraction(0, split, reveal, 1),
        child: const ArtImage('logo.png', fit: BoxFit.contain),
      ),
    ]);
  }
}

class _RectFraction extends CustomClipper<Rect> {
  _RectFraction(this.l, this.t, this.r, this.b);
  final double l, t, r, b;

  @override
  Rect getClip(Size s) =>
      Rect.fromLTRB(s.width * l - 8, s.height * t, s.width * r + (r >= 1 ? 8 : 0), s.height * b + (b >= 1 ? 8 : 0));

  @override
  bool shouldReclip(_RectFraction o) => o.l != l || o.t != t || o.r != r || o.b != b;
}
