import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.12 Staff Room: a cork board with pinned paper switches, then
/// printed lines. §3.14 Hand in apron: the staff notice confirm.
class StaffRoomScreen extends StatelessWidget {
  const StaffRoomScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).settings;
    final switches = <(String, String, bool, ValueChanged<bool>)>[
      ('Sound effects', 'sound', s.sfx, s.setSfx),
      ('Music', 'music', s.music, s.setMusic),
      ('Vibration', 'vibration', s.vibe, s.setVibe),
      ('Reduce motion', 'motion', s.reduceMotion, s.setReduceMotion),
    ];
    return Scaffold(
      backgroundColor: Palette.kraft,
      body: PaperBackground(
        color: Palette.kraft,
        child: SafeArea(
          child: Column(children: [
            const SheetTopBar(title: 'Settings'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  for (var i = 0; i < switches.length; i++)
                    _PinnedSlip(
                      angle: (i.isEven ? -0.6 : 0.5) * math.pi / 180,
                      icon: switches[i].$2,
                      child: PaperToggle(
                        label: switches[i].$1,
                        value: switches[i].$3,
                        // PaperToggle plays the tap after the change, so
                        // turning Sound effects off is silent.
                        onChanged: (v) => switches[i].$4(v),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _Line('Replay Tutorial', () => _push(context, Routes.firstDay)),
                  _Line('Privacy Policy', () => _push(context, Routes.privacy)),
                  _Line('Reset Progress', () => _handIn(context)),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _SmallLink(
                      label: 'Font licence',
                      onTap: () {
                        if (isTopRoute(context)) showLicensePage(context: context, applicationName: 'Trayway');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  static void _push(BuildContext context, String route) {
    if (isTopRoute(context)) Navigator.of(context).pushNamed(route);
  }

  static Future<void> _handIn(BuildContext context) async {
    if (!isTopRoute(context)) return;
    Sound.play(Sfx.tap);
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Palette.night.withValues(alpha: 0.55),
      builder: (_) => const _NoticeDialog(),
    );
    if (ok != true || !context.mounted) return;
    final nav = Navigator.of(context);
    await AppScope.read(context).progress.reset();
    Sound.play(Sfx.stamp);
    nav.pushNamedAndRemoveUntil(Routes.pass, (_) => false);
  }
}

class _PinnedSlip extends StatelessWidget {
  const _PinnedSlip({required this.angle, required this.icon, required this.child});
  final double angle;
  final String icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Transform.rotate(
        angle: angle,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
            decoration: BoxDecoration(
              color: Palette.paper,
              borderRadius: BorderRadius.circular(1),
              boxShadow: [
                BoxShadow(color: Palette.night.withValues(alpha: 0.18), blurRadius: 8, offset: const Offset(0, 3)),
              ],
            ),
            child: Row(children: [
              InkIcon(icon, size: 26),
              const SizedBox(width: 12),
              Expanded(child: child),
            ]),
          ),
          const Positioned(top: -6, left: 0, right: 0, child: Center(child: _Pin())),
        ]),
      ),
    );
  }
}

/// A tomato push-pin head with its teal key line (printed mark).
class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size(18, 18), painter: _PinPainter());
}

class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    canvas.drawCircle(c, r, Paint()..color = Palette.tomato);
    canvas.drawCircle(c + Palette.misregister, r, Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
    canvas.drawCircle(c - Offset(r * 0.3, r * 0.3), r * 0.25, Paint()..color = Palette.paper);
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.centerLeft,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Palette.kraftDeep, width: 1.5)),
            ),
            child: Row(children: [
              Expanded(
                child: Text(label,
                    style: TextStyles.heading.copyWith(fontSize: 18, color: Palette.night)),
              ),
              Transform.flip(flipX: true, child: const InkIcon('back', size: 20)),
            ]),
          ),
        ),
      );
}

class _SmallLink extends StatelessWidget {
  const _SmallLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(label,
                  style: TextStyles.label.copyWith(
                      color: Palette.night,
                      decoration: TextDecoration.underline,
                      decorationColor: Palette.night)),
            ),
          ),
        ),
      );
}

/// GDD §3.14: a staff notice sheet with a pin.
class _NoticeDialog extends StatelessWidget {
  const _NoticeDialog();

  /// Closes once: a double tap must not also pop the Staff Room.
  static void _close(BuildContext context, bool handIn) {
    if (isTopRoute(context)) Navigator.of(context).pop(handIn);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 20),
          decoration: BoxDecoration(
            color: Palette.paper,
            borderRadius: BorderRadius.circular(1),
            boxShadow: [
              BoxShadow(color: Palette.night.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3)),
            ],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PrintedTitle('Reset all progress?'),
            const SizedBox(height: 12),
            const Text(
              'All levels, stars, beans, shop items, achievements and streaks will be deleted. Your settings stay.',
              style: TextStyles.body,
            ),
            const SizedBox(height: 20),
            Focus(
              autofocus: true,
              child: PrintedLink(label: 'Cancel', onPressed: () => _close(context, false)),
            ),
            const SizedBox(height: 8),
            StampButton(label: 'Reset', expand: true, onPressed: () => _close(context, true)),
          ]),
        ),
        const Positioned(top: 0, left: 0, right: 0, child: Center(child: _Pin())),
      ]),
    );
  }
}
