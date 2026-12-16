import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/terraces.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.11 Night Service picker: one ticket per terrace under the string
/// lights. Tap an opened terrace → a run on its layout B.
class NightServiceScreen extends StatefulWidget {
  const NightServiceScreen({super.key});

  @override
  State<NightServiceScreen> createState() => _NightServiceScreenState();
}

class _NightServiceScreenState extends State<NightServiceScreen> {
  bool _busy = false;

  Future<void> _pick(int i) async {
    if (_busy || !isTopRoute(context)) return;
    _busy = true;
    Sound.play(Sfx.tap);
    Haptics.selection();
    final nav = Navigator.of(context);
    final config = await AppScope.read(context).progress.startNightService(i);
    if (mounted) await nav.pushNamed(Routes.shift, arguments: ShiftArgs(config));
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    return Scaffold(
      backgroundColor: kNavy,
      body: Stack(children: [
        Positioned(
          top: MediaQuery.paddingOf(context).top,
          left: 0,
          right: 0,
          height: 40,
          child: PaperBackground.grain
              ? const DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage('assets/art/string_lights.png'),
                      repeat: ImageRepeat.repeatX,
                      alignment: Alignment.topLeft,
                      scale: 2,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 26),
            const SheetTopBar(title: 'Night Service', ink: Palette.paper),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text('Pick a chapter',
                  style: TextStyles.body.copyWith(color: Palette.paper, fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                const gap = 14.0;
                final w = (box.maxWidth - 40 - gap) / 2;
                final h = ((box.maxHeight - 24 - gap) / 2).clamp(w * 1.05, w * 1.5);
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Wrap(spacing: gap, runSpacing: gap + 6, children: [
                    for (var i = 0; i < kTerraces.length; i++)
                      SizedBox(
                        width: w,
                        height: h,
                        child: _NightTicket(
                          index: i,
                          open: p.nightOpen && p.isTerraceOpen(i),
                          best: p.nightBest(i),
                          onTap: () => _pick(i),
                        ),
                      ),
                  ]),
                );
              }),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _NightTicket extends StatelessWidget {
  const _NightTicket({required this.index, required this.open, required this.best, required this.onTap});
  final int index;
  final bool open;
  final int best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = kTerraces[index];
    final String label;
    final Widget face;
    if (open) {
      label = '${t.name}. Best ${formatBeans(best)}';
      face = TicketPaper(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, maxLines: 2, style: TextStyles.heading.copyWith(fontSize: 17, height: 1.1)),
          const SizedBox(height: 6),
          Expanded(child: Center(child: ArtImage('ticket_${t.id}.png'))),
          const SizedBox(height: 6),
          Text('Best ${formatBeans(best)}', style: TextStyles.tabular(TextStyles.label.copyWith(fontSize: 14))),
        ]),
      );
    } else {
      final line = 'Opens with ${t.name}';
      label = '${t.name}. $line';
      face = TicketPaper(
        color: Palette.kraft,
        image: 'ticket_back.png',
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          const InkIcon('padlock', size: 28),
          const SizedBox(height: 8),
          PaperChip(line),
        ]),
      );
    }
    return LiftTap(
      label: label,
      onTap: open ? onTap : null,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(top: 6, child: face),
        const Positioned(top: -4, left: 0, right: 0, child: Center(child: RailClip(width: 36))),
      ]),
    );
  }
}
