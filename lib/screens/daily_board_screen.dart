import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/terraces.dart';
import '../engine/config.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.10 The Daily Board: a chalkboard page.
class DailyBoardScreen extends StatelessWidget {
  const DailyBoardScreen({super.key});

  static const _chalk = Palette.paper;
  static final _chalkSoft = Palette.paper.withValues(alpha: 0.78);

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    final board = p.dailyBoard;
    final cfg = board.config;
    final terrace = kTerraces[cfg.terraceIndex];
    final now = p.clock();
    final date = '${kWeekdays[now.weekday - 1]} ${now.day} ${kMonths[now.month - 1]}';
    final (twist, twistLine) = switch (board.twist) {
      Twist.busyDay => ('Busy Day', 'The tour bus comes twice.'),
      Twist.vipDay => ('VIP Day', 'More VIPs in every level.'),
      Twist.cupDay => ('Cup Day', 'Quick Cups keep coming.'),
      Twist.none => ('Daily Challenge', ''),
    };
    final body = TextStyles.body.copyWith(color: _chalk);
    final soft = TextStyles.label.copyWith(color: _chalkSoft, fontSize: 15);

    return Scaffold(
      backgroundColor: Palette.night,
      body: SafeArea(
        child: Column(
          children: [
            const SheetTopBar(title: 'Daily Challenge', ink: _chalk),
            Expanded(
              child: Container(
                // The board's kraft wooden frame.
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                decoration: BoxDecoration(border: Border.all(color: Palette.kraftDeep, width: 6)),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                  children: [
                    Text(date, style: soft),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      child: Text(
                        'Today: ${terrace.name} Level ${cfg.number}',
                        style: TextStyles.heading.copyWith(color: _chalk, fontSize: 24),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(border: Border.all(color: _chalkSoft, width: 1.5)),
                        child: ArtImage('ticket_${terrace.id}.png', width: 200, height: 150),
                      ),
                    ),
                    const SizedBox(height: 20),
                    DashedRule(color: _chalkSoft, dash: 8, gap: 6),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const InkIcon('chalk', size: 28, color: _chalk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(twist, style: TextStyles.title.copyWith(color: _chalk, fontSize: 28)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(twistLine, style: body),
                    const SizedBox(height: 16),
                    DashedRule(color: _chalkSoft, dash: 8, gap: 6),
                    const SizedBox(height: 12),
                    _ChalkLine(
                      label: 'Best today',
                      child: BeanAmount(p.dailyBestToday, style: _num),
                    ),
                    _ChalkLine(
                      label: 'Streak',
                      semantic: 'Streak ${p.regulars} (best ${p.regularsBest})',
                      child: Text('${p.regulars} (best ${p.regularsBest})', style: _num),
                    ),
                    const SizedBox(height: 24),
                    StampButton(
                      label: 'Play',
                      expand: true,
                      onPressed: () {
                        if (!isTopRoute(context)) return;
                        Sound.play(Sfx.stamp);
                        Haptics.selection();
                        Navigator.of(context).pushNamed(Routes.shift, arguments: ShiftArgs(cfg));
                      },
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: p.dailyDoneToday
                          ? TickedText('Bonus collected', style: soft, tick: const Color(0xFF8CC98A))
                          : Text(
                              'Daily bonus +100 beans the first time today',
                              textAlign: TextAlign.center,
                              style: soft,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static final _num = TextStyles.tabular(
    TextStyles.label.copyWith(color: _chalk, fontSize: 17, fontWeight: FontWeight.w800),
  );
}

class _ChalkLine extends StatelessWidget {
  const _ChalkLine({required this.label, required this.child, this.semantic});
  final String label;
  final Widget child;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyles.label.copyWith(color: Palette.paper.withValues(alpha: 0.78), fontSize: 15),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );
    return semantic == null ? row : Semantics(label: semantic, excludeSemantics: true, child: row);
  }
}
