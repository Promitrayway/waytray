import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/locker_items.dart';
import '../state/progress_store.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import '../widgets/tickets.dart';

/// GDD §3.8 Locker: the open staff locker (kraft). Top half Kit on hooks,
/// bottom half Aprons on hangers (3 × 2 swatches).
class LockerScreen extends StatelessWidget {
  const LockerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).progress;
    return Scaffold(
      backgroundColor: Palette.kraft,
      body: PaperBackground(
        color: Palette.kraft,
        child: SafeArea(
          child: Column(children: [
            SheetTopBar(title: 'Shop', trailing: BeanPouch(beans: p.pocket)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  const _Section('Upgrades'),
                  for (final u in kUpgrades) _KitRow(item: u, progress: p),
                  const SizedBox(height: 28),
                  const _Section('Aprons'),
                  const SizedBox(height: 8),
                  _ApronGrid(progress: p),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Section head with the locker rod under it.
class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyles.heading.copyWith(color: Palette.night, fontSize: 22),
            semanticsLabel: title),
        const SizedBox(height: 6),
        Container(
          height: 6,
          decoration: BoxDecoration(
            color: kRailSteel,
            border: Border.all(color: Palette.ink, width: 1.2),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ]);
}

/// The disabled state for an unaffordable item.
Widget _need(int more) => PaperChip('Need ${formatBeans(more)} more');

/// One purchase at a time: a double tap on Buy must not charge twice while
/// the first purchase is still being saved.
bool _buying = false;

Future<void> _buy(Future<bool> Function() buy) async {
  if (_buying) return;
  _buying = true;
  try {
    if (await buy()) {
      Sound.play(Sfx.buy);
      Haptics.medium();
    }
  } finally {
    _buying = false;
  }
}

class _KitRow extends StatelessWidget {
  const _KitRow({required this.item, required this.progress});
  final UpgradeItem item;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final level = progress.upgradeLevel(item.id);
    final price = progress.nextUpgradePrice(item.id);
    final textNight = TextStyles.body.copyWith(color: Palette.night);
    Widget action;
    if (price == null) {
      action = Semantics(
        label: '${item.name} Max',
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          child: TickedText('Max', style: TextStyles.label.copyWith(color: Palette.night, fontSize: 16), tick: Palette.ink),
        ),
      );
    } else if (progress.pocket < price) {
      action = _need(price - progress.pocket);
    } else {
      action = MiniStamp(
        label: 'Buy',
        semanticLabel: 'Buy ${item.name} Lv ${level + 1} for ${formatBeans(price)} beans',
        onPressed: () => _buy(() => progress.buyUpgrade(item.id)),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Palette.kraftDeep, width: 1.5)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Hook on the rod.
        const Padding(
          padding: EdgeInsets.only(top: 2, right: 10),
          child: CustomPaint(size: Size(18, 28), painter: _HookPainter()),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, style: TextStyles.heading.copyWith(color: Palette.night, fontSize: 18)),
            const SizedBox(height: 2),
            Text(item.line, style: textNight.copyWith(fontSize: 15), maxLines: 2),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  label: 'Lv $level/${item.maxLevel}',
                  excludeSemantics: true,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < item.maxLevel; i++)
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < level ? Palette.ink : null,
                          border: Border.all(color: Palette.ink, width: 1.5),
                        ),
                      ),
                    const SizedBox(width: 2),
                    Text('Lv $level/${item.maxLevel}',
                        style: TextStyles.tabular(TextStyles.label.copyWith(color: Palette.night))),
                  ]),
                ),
                if (price != null)
                  BeanAmount(price,
                      style: TextStyles.label.copyWith(color: Palette.night, fontSize: 16, fontWeight: FontWeight.w800)),
                action,
              ],
            ),
          ]),
        ),
      ]),
    );
  }
}

class _HookPainter extends CustomPainter {
  const _HookPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final path = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w / 2, size.height * 0.55)
      ..arcToPoint(Offset(w * 0.1, size.height * 0.55), radius: Radius.circular(w * 0.2));
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_HookPainter old) => false;
}

class _ApronGrid extends StatelessWidget {
  const _ApronGrid({required this.progress});
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final w = (box.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: 18,
        children: [for (final a in kAprons) SizedBox(width: w, child: _ApronSwatch(item: a, progress: progress))],
      );
    });
  }
}

class _ApronSwatch extends StatelessWidget {
  const _ApronSwatch({required this.item, required this.progress});
  final ApronItem item;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final owned = progress.ownedAprons.contains(item.id);
    final worn = progress.apron == item.id;
    final night = TextStyles.label.copyWith(color: Palette.night);
    Widget action;
    if (worn) {
      action = Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        child: TickedText('Worn', style: night.copyWith(fontWeight: FontWeight.w800), tick: Palette.ink),
      );
    } else if (owned) {
      action = PrintedLink(
        label: 'Wear',
        color: Palette.night,
        onPressed: () {
          Sound.play(Sfx.tap);
          progress.wearApron(item.id);
        },
      );
    } else if (progress.pocket < item.price) {
      action = _need(item.price - progress.pocket);
    } else {
      action = MiniStamp(
        label: 'Buy',
        semanticLabel: 'Buy ${item.name} apron for ${formatBeans(item.price)} beans',
        onPressed: () => _buy(() => progress.buyApron(item.id)),
      );
    }
    final String label = worn
        ? '${item.name} apron, Worn ✓'
        : owned
            ? '${item.name} apron, owned'
            : '${item.name} apron, ${formatBeans(item.price)} beans';
    return Column(children: [
      // Hanger.
      const CustomPaint(size: Size(46, 14), painter: _HangerPainter()),
      Semantics(
        label: label,
        excludeSemantics: true,
        child: Container(
          height: 92,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Palette.paper,
            borderRadius: BorderRadius.circular(2),
            border: worn ? Border.all(color: Palette.ink, width: 2.5) : null,
          ),
          // Frame 1 of the 2-frame sheet (144 × 192 each).
          child: Center(
            child: SizedBox(
              width: 84 * 144 / 192,
              height: 84,
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: 84 * 288 / 192,
                  alignment: Alignment.centerLeft,
                  child: ArtImage('juno_${item.id}.png', width: 84 * 288 / 192, height: 84, fit: BoxFit.fill),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(item.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyles.label.copyWith(color: Palette.night, fontWeight: FontWeight.w800)),
      if (!owned) ...[
        const SizedBox(height: 2),
        BeanAmount(item.price, iconSize: 16, style: night),
      ],
      const SizedBox(height: 4),
      action,
    ]);
  }
}

class _HangerPainter extends CustomPainter {
  const _HangerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w / 2 - 3, 3)
      ..arcToPoint(Offset(w / 2 + 3, 3), radius: const Radius.circular(3))
      ..lineTo(w / 2, h * 0.45)
      ..lineTo(w * 0.04, h)
      ..lineTo(w * 0.96, h)
      ..lineTo(w / 2, h * 0.45);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_HangerPainter old) => false;
}
