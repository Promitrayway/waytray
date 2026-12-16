import 'package:flutter/material.dart';

import '../../game/sprites.dart';
import '../../theme/palette.dart';
import '../../theme/text_styles.dart';

/// The big event banners (GDD §3.4). "mrrp!" and "hmph…" are small and
/// painted on the board next to Juno / the table instead.
enum BannerKind { tourBus, quickCup, hotStreak }

/// One banner sliding in under the streak bar for [life] seconds. [age] is
/// seconds since it was raised on the board clock (so pause freezes it).
class ShiftBanner extends StatelessWidget {
  const ShiftBanner({super.key, required this.kind, required this.age, required this.reduceMotion});

  static const double life = 1.2;
  static const double slideIn = 0.18;
  static const double fadeOut = 0.15;

  final BannerKind kind;
  final double age;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    if (age < 0 || age > life) return const SizedBox.shrink();
    final (text, fill, ink) = switch (kind) {
      BannerKind.tourBus => ('TOUR BUS!', Palette.tomato, Palette.paper),
      BannerKind.quickCup => ('Quick Cup!', Palette.butter, Palette.night),
      BannerKind.hotStreak => ('Hot Streak ×2!', Palette.ink, Palette.paper),
    };
    final bus = kind == BannerKind.tourBus ? Sprites.get('bus') : null;
    final slideT = reduceMotion ? 1.0 : Curves.easeOutCubic.transform((age / slideIn).clamp(0, 1));
    final fade = reduceMotion ? 1.0 : ((life - age) / fadeOut).clamp(0.0, 1.0);
    final busT = reduceMotion ? 1.0 : Curves.easeOutCubic.transform((age / 0.6).clamp(0, 1));

    final band = Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (bus != null)
          Transform.translate(
            offset: Offset(-40 * (1 - busT), 0),
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: SizedBox(width: 64, height: 40, child: RawImage(image: bus, filterQuality: FilterQuality.medium)),
            ),
          ),
        Text(text,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyles.title.copyWith(color: ink, fontSize: 30)),
      ]),
    );
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: text,
        excludeSemantics: true,
        child: Opacity(
          opacity: fade,
          child: FractionalTranslation(
            translation: Offset(-1.2 * (1 - slideT), 0),
            child: Stack(children: [
              // Misregistered teal key line under the printed band.
              Positioned.fill(
                child: Transform.translate(
                  offset: Palette.misregister * 1.5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: Palette.ink, width: 2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              band,
            ]),
          ),
        ),
      ),
    );
  }
}
