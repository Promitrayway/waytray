import 'package:flutter/material.dart';

import '../../audio/sound.dart';
import '../../theme/palette.dart';
import '../../theme/text_styles.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/paper.dart';

/// Break Room (GDD §3.5): a cream napkin folded over the dimmed terrace.
class BreakRoom extends StatelessWidget {
  const BreakRoom({
    super.key,
    required this.sittingName,
    required this.onResume,
    required this.onRestart,
    required this.onClockOut,
  });

  final String sittingName;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onClockOut;

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    VoidCallback tap(VoidCallback f) => () {
          Sound.play(Sfx.tap);
          f();
        };
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          onTap: tap(onResume),
          child: ColoredBox(color: Palette.night.withValues(alpha: 0.55)),
        ),
      ),
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Transform.rotate(
              angle: -0.012,
              child: CustomPaint(
                foregroundPainter: _FoldPainter(),
                child: Material(
                  type: MaterialType.transparency,
                  child: PaperBackground(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PrintedTitle('Paused'),
                          const SizedBox(height: 6),
                          Text(sittingName, style: TextStyles.label.copyWith(color: Palette.inkSoft)),
                          const SizedBox(height: 20),
                          StampButton(label: 'Resume', onPressed: tap(onResume), expand: true),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
                              PrintedLink(label: 'Restart', onPressed: tap(onRestart)),
                              PrintedLink(label: 'Quit Level', onPressed: tap(onClockOut)),
                            ]),
                          ),
                          const SizedBox(height: 16),
                          PaperToggle(
                            label: 'Sound effects',
                            value: settings.sfx,
                            onChanged: (v) {
                              settings.setSfx(v);
                              Sound.play(Sfx.tap);
                            },
                          ),
                          PaperToggle(
                            label: 'Music',
                            value: settings.music,
                            onChanged: (v) {
                              settings.setMusic(v);
                              Sound.play(Sfx.tap);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The napkin's fold crease (a soft kraft line across the middle).
class _FoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.5;
    canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Palette.kraftDeep.withValues(alpha: 0.35)
          ..strokeWidth = 1);
    canvas.drawRect(
        (Offset.zero & size).translate(Palette.misregister.dx, Palette.misregister.dy),
        Paint()
          ..color = Palette.ink.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_FoldPainter old) => false;
}
